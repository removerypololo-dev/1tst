--[[
    PynyxDLC V21 | Mobile Only (Delta APK)
    Clean rewrite:
    - No ESP lag (per-frame update)
    - Aimbot strictly centered (ViewportSize/2)
    - Touch-friendly adaptive UI
    - Safe Drawing API fallback
]]

if type(getgenv) == "function" and type(getgenv().PynyxDLC_Cleanup) == "function" then
    pcall(getgenv().PynyxDLC_Cleanup)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")

local LP = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ================= CONFIG =================
local Config = {
    Brand = "PynyxDLC",
    Version = "V21",

    ESP = {
        Master     = true,
        Players    = true,
        NPCs       = true,
        Boxes      = true,
        Skeletons  = true,
        Names      = true,
        Distance   = true,
        Health     = true,
        MaxDist    = 600,
    },

    AIM = {
        Enabled     = true,
        Players     = true,
        NPCs        = true,
        WallCheck   = true,
        Bone        = "Head",
        Priority    = "FOV",       -- "FOV" | "Distance"
        FOV         = 130,
        ShowFOV     = true,
        Smooth      = 0.22,        -- 1 = мгновенно, 0.05 = плавно
        MaxDist     = 450,
        TeamCheck   = true,
    },

    Menu = {
        W = 320,
        H = 360,
        Bg    = Color3.fromRGB(10, 10, 10),
        Card  = Color3.fromRGB(20, 20, 20),
        Line  = Color3.fromRGB(80, 80, 80),
        Text  = Color3.fromRGB(245, 245, 245),
        Dim   = Color3.fromRGB(160, 160, 160),
        On    = Color3.fromRGB(250, 250, 250),
        OnTxt = Color3.fromRGB(10, 10, 10),
        Off   = Color3.fromRGB(28, 28, 28),
        Accent= Color3.fromRGB(255, 255, 255),
    },
}

-- ================= STATE =================
local State = {
    Running    = true,
    MenuOpen   = false,
    Tab        = "ESP",
    FPS        = 60,
    _fpsAcc    = 0,
    _fpsFrames = 0,
    Targets    = {},   -- [Model] = { model, root, head, hum, bones, isNpc, name }
    Visuals    = {},   -- [Model] = { box, label, bones[] }
    Conns      = {},
    LocalChar  = nil,
    LocalRoot  = nil,
    LastCenter = Vector2.zero,
}

local function track(c)
    if c then table.insert(State.Conns, c) end
    return c
end

local function create(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end

local function corner(o, r)
    create("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o)
end

local function stroke(o, color, thick, trans)
    local s = create("UIStroke", { Color = color or Config.Menu.Line, Thickness = thick or 1 }, o)
    s.Transparency = trans or 0
    return s
end

-- ================= GUI PARENT =================
local function getGuiParent()
    local ok, res = pcall(function()
        local probe = Instance.new("Folder")
        probe.Parent = CoreGui
        probe:Destroy()
        return CoreGui
    end)
    if ok and res then return res end
    return LP:WaitForChild("PlayerGui", 5) or LP:FindFirstChildOfClass("PlayerGui")
end

local guiParent = getGuiParent()
local old = guiParent:FindFirstChild("PynyxDLC_GUI")
if old then old:Destroy() end

local GUI = Instance.new("ScreenGui")
GUI.Name = "PynyxDLC_GUI"
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = guiParent

-- ================= WATERMARK =================
local WM = create("TextButton", {
    Name = "Watermark",
    Size = UDim2.fromOffset(210, 24),
    Position = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Text = "",
    ZIndex = 100,
}, GUI)
corner(WM, 6); stroke(WM, Color3.fromRGB(255, 255, 255), 1, 0.4)

local WmText = create("TextLabel", {
    Size = UDim2.new(1, -10, 1, 0),
    Position = UDim2.fromOffset(6, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.Code,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextColor3 = Color3.fromRGB(245, 245, 245),
    Text = "60 FPS | PynyxDLC V21",
    ZIndex = 101,
}, WM)

-- ================= MENU =================
local vs = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
local MW = math.clamp(math.floor(vs.X * 0.86), 280, Config.Menu.W)
local MH = math.clamp(math.floor(vs.Y * 0.65), 300, Config.Menu.H)

local Menu = create("Frame", {
    Name = "Menu",
    Size = UDim2.fromOffset(MW, MH),
    Position = UDim2.new(0.5, -math.floor(MW/2), 0.5, -math.floor(MH/2)),
    BackgroundColor3 = Config.Menu.Bg,
    BackgroundTransparency = 0.03,
    BorderSizePixel = 0,
    Active = true,
    Visible = false,
    ZIndex = 50,
}, GUI)
corner(Menu, 10); stroke(Menu, Config.Menu.Accent, 1.5, 0.2)

local mScale = create("UIScale", { Scale = 1 }, Menu)

local Header = create("TextButton", {
    Size = UDim2.new(1, 0, 0, 40),
    Position = UDim2.fromOffset(0, 0),
    BackgroundColor3 = Config.Menu.Card,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    ZIndex = 51,
}, Menu)
corner(Header, 10)

create("TextLabel", {
    Size = UDim2.new(1, -44, 1, 0),
    Position = UDim2.fromOffset(12, 0),
    BackgroundTransparency = 1,
    Text = "PYNYXDLC // " .. Config.Version,
    TextColor3 = Config.Menu.Text,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 52,
}, Header)

local CloseBtn = create("TextButton", {
    Size = UDim2.fromOffset(28, 24),
    Position = UDim2.new(1, -34, 0, 8),
    BackgroundColor3 = Config.Menu.Off,
    Text = "×",
    TextColor3 = Config.Menu.Text,
    Font = Enum.Font.GothamBold,
    TextSize = 16,
    BorderSizePixel = 0,
    ZIndex = 52,
}, Header)
corner(CloseBtn, 5)

-- Tabs
local Tabs = create("Frame", {
    Size = UDim2.new(1, -20, 0, 30),
    Position = UDim2.fromOffset(10, 46),
    BackgroundTransparency = 1,
    ZIndex = 51,
}, Menu)

local function mkTab(text, x)
    local b = create("TextButton", {
        Size = UDim2.fromOffset(80, 26),
        Position = UDim2.fromOffset(x, 2),
        BackgroundColor3 = Config.Menu.Off,
        Text = text,
        TextColor3 = Config.Menu.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        ZIndex = 52,
    }, Tabs)
    corner(b, 5)
    return b
end

local TabESP = mkTab("ESP", 0)
local TabAIM = mkTab("AIM", 84)

local Scroll = create("ScrollingFrame", {
    Position = UDim2.fromOffset(10, 82),
    Size = UDim2.new(1, -20, 1, -92),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ZIndex = 51,
}, Menu)

local Layout = create("UIListLayout", {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, Scroll)

local function setTab(name)
    State.Tab = name
    TabESP.BackgroundColor3 = (name == "ESP") and Config.Menu.On or Config.Menu.Off
    TabESP.TextColor3 = (name == "ESP") and Config.Menu.OnTxt or Config.Menu.Dim
    TabAIM.BackgroundColor3 = (name == "AIM") and Config.Menu.On or Config.Menu.Off
    TabAIM.TextColor3 = (name == "AIM") and Config.Menu.OnTxt or Config.Menu.Dim
    for _, c in ipairs(Scroll:GetChildren()) do
        if c:IsA("GuiObject") and c:GetAttribute("Tab") then
            c.Visible = (c:GetAttribute("Tab") == name)
        end
    end
    Layout:ApplyLayout()
end

track(TabESP.MouseButton1Click:Connect(function() setTab("ESP") end))
track(TabAIM.MouseButton1Click:Connect(function() setTab("AIM") end))

-- Toggle / Slider / Cycle
local function addToggle(label, getter, setter, tab)
    local b = create("TextButton", {
        Size = UDim2.new(1, -4, 0, 30),
        BackgroundColor3 = Config.Menu.Card,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ZIndex = 52,
    }, Scroll)
    corner(b, 6)
    b:SetAttribute("Tab", tab)

    create("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(0.7, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Config.Menu.Text,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 53,
    }, b)

    local pill = create("TextLabel", {
        Position = UDim2.new(1, -46, 0.5, -10),
        Size = UDim2.fromOffset(38, 20),
        TextColor3 = Config.Menu.OnTxt,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        ZIndex = 53,
    }, b)
    corner(pill, 4)

    local function refresh()
        local on = getter()
        pill.Text = on and "ON" or "OFF"
        pill.BackgroundColor3 = on and Config.Menu.On or Config.Menu.Off
        pill.TextColor3 = on and Config.Menu.OnTxt or Config.Menu.Dim
    end
    refresh()

    track(b.MouseButton1Click:Connect(function()
        setter(not getter())
        refresh()
    end))
end

local function addSlider(label, getter, setter, min, max, step, tab, isFloat)
    local holder = create("Frame", {
        Size = UDim2.new(1, -4, 0, 44),
        BackgroundColor3 = Config.Menu.Card,
        BorderSizePixel = 0,
        ZIndex = 52,
    }, Scroll)
    corner(holder, 6)
    holder:SetAttribute("Tab", tab)

    create("TextLabel", {
        Position = UDim2.fromOffset(10, 2),
        Size = UDim2.new(0.6, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Config.Menu.Text,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 53,
    }, holder)

    local valLbl = create("TextLabel", {
        Position = UDim2.new(1, -64, 2, 0),
        Size = UDim2.fromOffset(58, 18),
        BackgroundTransparency = 1,
        TextColor3 = Config.Menu.Accent,
        TextSize = 11,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Right,
        ZIndex = 53,
    }, holder)

    local bar = create("TextButton", {
        Position = UDim2.fromOffset(10, 24),
        Size = UDim2.new(1, -20, 0, 10),
        BackgroundColor3 = Color3.fromRGB(45, 45, 45),
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ZIndex = 53,
    }, holder)
    corner(bar, 5)

    local fill = create("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Config.Menu.On,
        BorderSizePixel = 0,
        ZIndex = 54,
    }, bar)
    corner(fill, 5)

    local function refresh()
        local v = getter()
        local k = math.clamp((v - min) / (max - min), 0, 1)
        fill.Size = UDim2.new(k, 0, 1, 0)
        valLbl.Text = isFloat and string.format("%.2f", v) or tostring(math.floor(v + 0.5))
    end

    local dragging = false
    local function setFromX(x)
        local r = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
        local raw = min + (max - min) * r
        local v = math.floor(raw / step + 0.5) * step
        setter(math.clamp(v, min, max))
        refresh()
    end

    track(bar.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(inp.Position.X)
        end
    end))
    track(bar.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    track(UserInputService.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            setFromX(inp.Position.X)
        end
    end))

    refresh()
end

local function addCycle(label, options, getter, setter, tab)
    local b = create("TextButton", {
        Size = UDim2.new(1, -4, 0, 30),
        BackgroundColor3 = Config.Menu.Card,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ZIndex = 52,
    }, Scroll)
    corner(b, 6)
    b:SetAttribute("Tab", tab)

    create("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(0.55, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Config.Menu.Text,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 53,
    }, b)

    local val = create("TextLabel", {
        Position = UDim2.new(1, -110, 0, 5),
        Size = UDim2.fromOffset(100, 20),
        BackgroundColor3 = Config.Menu.Off,
        TextColor3 = Config.Menu.Text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        ZIndex = 53,
    }, b)
    corner(val, 4)

    local function refresh()
        val.Text = tostring(getter())
    end
    refresh()

    track(b.MouseButton1Click:Connect(function()
        local cur = getter()
        local idx = 1
        for i, opt in ipairs(options) do
            if opt == cur then idx = i; break end
        end
        idx = idx % #options + 1
        setter(options[idx])
        refresh()
    end))
end

-- ESP controls
addToggle("Master ESP",  function() return Config.ESP.Master end,  function(v) Config.ESP.Master = v end,  "ESP")
addToggle("Players",     function() return Config.ESP.Players end, function(v) Config.ESP.Players = v end, "ESP")
addToggle("NPCs",        function() return Config.ESP.NPCs end,    function(v) Config.ESP.NPCs = v end,    "ESP")
addToggle("Boxes",       function() return Config.ESP.Boxes end,   function(v) Config.ESP.Boxes = v end,   "ESP")
addToggle("Skeletons",   function() return Config.ESP.Skeletons end, function(v) Config.ESP.Skeletons = v end, "ESP")
addToggle("Names",       function() return Config.ESP.Names end,   function(v) Config.ESP.Names = v end,   "ESP")
addToggle("Distance",    function() return Config.ESP.Distance end,function(v) Config.ESP.Distance = v end,"ESP")
addToggle("Health",      function() return Config.ESP.Health end,  function(v) Config.ESP.Health = v end,  "ESP")
addSlider("Max Distance", function() return Config.ESP.MaxDist end, function(v) Config.ESP.MaxDist = v end, 50, 2000, 50, "ESP")

-- AIM controls
addToggle("AIM Enabled", function() return Config.AIM.Enabled end, function(v) Config.AIM.Enabled = v end, "AIM")
addToggle("Wall Check",  function() return Config.AIM.WallCheck end,function(v) Config.AIM.WallCheck = v end, "AIM")
addToggle("Team Check",  function() return Config.AIM.TeamCheck end,function(v) Config.AIM.TeamCheck = v end, "AIM")
addToggle("Show FOV",    function() return Config.AIM.ShowFOV end, function(v) Config.AIM.ShowFOV = v end, "AIM")
addToggle("Target Players", function() return Config.AIM.Players end, function(v) Config.AIM.Players = v end, "AIM")
addToggle("Target NPCs",    function() return Config.AIM.NPCs end,    function(v) Config.AIM.NPCs = v end,    "AIM")
addCycle("Bone", { "Head", "HumanoidRootPart", "UpperTorso", "Nearest" }, function() return Config.AIM.Bone end, function(v) Config.AIM.Bone = v end, "AIM")
addCycle("Priority", { "FOV", "Distance" }, function() return Config.AIM.Priority end, function(v) Config.AIM.Priority = v end, "AIM")
addSlider("FOV Radius", function() return Config.AIM.FOV end, function(v) Config.AIM.FOV = v end, 20, 400, 5, "AIM")
addSlider("Smooth", function() return Config.AIM.Smooth end, function(v) Config.AIM.Smooth = v end, 0.05, 1, 0.05, "AIM", true)
addSlider("Aim Max Dist", function() return Config.AIM.MaxDist end, function(v) Config.AIM.MaxDist = v end, 50, 1200, 50, "AIM")

setTab("ESP")

-- ================= DRAG =================
do
    local active, startPos, startMenu = nil, Vector2.zero, UDim2.new()
    track(Header.InputBegan:Connect(function(inp)
        if active then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            active = inp
            startPos = Vector2.new(inp.Position.X, inp.Position.Y)
            startMenu = Menu.Position
        end
    end))
    track(UserInputService.InputChanged:Connect(function(inp)
        if inp == active and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local d = Vector2.new(inp.Position.X, inp.Position.Y) - startPos
            local vp = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
            local maxX = math.max(0, vp.X - Menu.AbsoluteSize.X)
            local maxY = math.max(0, vp.Y - Menu.AbsoluteSize.Y)
            Menu.Position = UDim2.fromOffset(
                math.clamp(startMenu.X.Offset + d.X, 0, maxX),
                math.clamp(startMenu.Y.Offset + d.Y, 0, maxY)
            )
        end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if inp == active then active = nil end
    end))
end

-- ================= MENU TOGGLE =================
local function setMenu(open)
    State.MenuOpen = open
    Menu.Visible = open
end
track(CloseBtn.MouseButton1Click:Connect(function() setMenu(false) end))

-- double tap
local lastTap = 0
local function toggleMenu() setMenu(not State.MenuOpen) end

track(UserInputService.InputBegan:Connect(function(inp, gp)
    if gp then return end
    if inp.UserInputType == Enum.UserInputType.Touch then
        local now = tick()
        if now - lastTap <= 0.30 then
            toggleMenu()
            lastTap = 0
        else
            lastTap = now
        end
    elseif inp.KeyCode == Enum.KeyCode.RightShift then
        toggleMenu()
    end
end))

-- ================= DRAWING =================
local function canDraw()
    if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then return false end
    local ok, obj = pcall(function() return Drawing.new("Line") end)
    if not ok or not obj then return false end
    pcall(function()
        if type(obj.Remove) == "function" then obj:Remove()
        elseif type(obj.Destroy) == "function" then obj:Destroy() end
    end)
    return true
end
local HasDrawing = canDraw()

local function newD(kind)
    if not HasDrawing then return nil end
    local ok, o = pcall(function() return Drawing.new(kind) end)
    if ok and o then return o end
    return nil
end

local function killD(o)
    if not o then return end
    pcall(function()
        if type(o.Remove) == "function" then o:Remove()
        elseif type(o.Destroy) == "function" then o:Destroy() end
    end)
end

local fovCircle = newD("Circle")
if fovCircle then
    fovCircle.Visible = false
    fovCircle.Thickness = 1.5
    fovCircle.NumSides = 72
    fovCircle.Filled = false
    fovCircle.Color = Color3.fromRGB(255, 255, 255)
    fovCircle.Transparency = 0.85
end

-- ================= TARGET CACHE =================
local BONES = {
    {"Head","UpperTorso"},{"Head","Torso"},
    {"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"UpperTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"Torso","Left Arm"},{"Torso","Right Arm"},{"Torso","Left Leg"},{"Torso","Right Leg"},
}

local function getCore(model)
    local root = model:FindFirstChild("HumanoidRootPart")
              or model:FindFirstChild("UpperTorso")
              or model:FindFirstChild("Torso")
              or model.PrimaryPart
    local head = model:FindFirstChild("Head")
    local hum  = model:FindFirstChildOfClass("Humanoid")
    return root, head, hum
end

local function buildBones(model)
    local list = {}
    for i, pair in ipairs(BONES) do
        local a = model:FindFirstChild(pair[1])
        local b = model:FindFirstChild(pair[2])
        if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
            list[i] = { a, b }
        end
    end
    return list
end

local function removeTarget(model)
    local e = State.Visuals[model]
    if e then
        killD(e.box); killD(e.label)
        if e.bones then for _, b in ipairs(e.bones) do killD(b) end end
        State.Visuals[model] = nil
    end
    State.Targets[model] = nil
end

local function evaluate(model)
    if not model or not model:IsA("Model") or model == State.LocalChar then
        removeTarget(model); return
    end
    if not model:IsDescendantOf(Workspace) then
        removeTarget(model); return
    end
    local root, head, hum = getCore(model)
    if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
        removeTarget(model); return
    end
    local plr = Players:GetPlayerFromCharacter(model)
    local isNpc = (plr == nil)
    local name = plr and plr.Name or model.Name
    State.Targets[model] = {
        model = model, root = root, head = head, hum = hum,
        isNpc = isNpc, name = name, bones = buildBones(model),
    }
end

local function refreshLocal(char)
    State.LocalChar = char
    if char then
        local root = getCore(char)
        State.LocalRoot = root
        removeTarget(char)
    else
        State.LocalRoot = nil
    end
end

-- initial scan
for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LP and p.Character then evaluate(p.Character) end
end
for _, d in ipairs(Workspace:GetDescendants()) do
    if d:IsA("Model") then evaluate(d) end
end

track(Workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") then evaluate(d)
    elseif d.Parent and d.Parent:IsA("Model") then evaluate(d.Parent) end
end))
track(Workspace.DescendantRemoving:Connect(function(d)
    if d:IsA("Model") then removeTarget(d)
    elseif State.Targets[d] then removeTarget(d)
    elseif d.Parent and State.Targets[d.Parent] then evaluate(d.Parent) end
end))
track(Players.PlayerAdded:Connect(function(p)
    if p == LP then return end
    track(p.CharacterAdded:Connect(function(c) evaluate(c) end))
    track(p.CharacterRemoving:Connect(function(c) removeTarget(c) end))
    if p.Character then evaluate(p.Character) end
end))
for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LP then
        track(p.CharacterAdded:Connect(function(c) evaluate(c) end))
        track(p.CharacterRemoving:Connect(function(c) removeTarget(c) end))
    end
end
track(Players.PlayerRemoving:Connect(function(p)
    if p.Character then removeTarget(p.Character) end
end))
track(LP.CharacterAdded:Connect(function(c) refreshLocal(c) end))
track(LP.CharacterRemoving:Connect(function(c)
    if State.LocalChar == c then refreshLocal(nil) end
end))
if LP.Character then refreshLocal(LP.Character) end
track(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    Camera = Workspace.CurrentCamera
end))

-- ================= UTILITIES =================
local function getCenter()
    if not Camera then return Vector2.zero end
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X * 0.5, vp.Y * 0.5)
end

local function toScreen(pos)
    if not Camera then return nil end
    local sp, on = Camera:WorldToViewportPoint(pos)
    if not on or sp.Z <= 0 then return nil end
    return Vector2.new(sp.X, sp.Y)
end

local function sameTeam(plr)
    if not Config.AIM.TeamCheck then return false end
    if not plr or not plr.Team or not LP.Team then return false end
    return plr.Team == LP.Team
end

local function wallVisible(targetModel, targetPos)
    if not Config.AIM.WallCheck then return true end
    if not Camera then return false end
    local origin = Camera.CFrame.Position
    local dir = targetPos - origin
    if dir.Magnitude <= 0.01 then return true end
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local filt = { Camera }
    if State.LocalChar then table.insert(filt, State.LocalChar) end
    if targetModel then table.insert(filt, targetModel) end
    rp.FilterDescendantsInstances = filt
    rp.IgnoreWater = true
    return Workspace:Raycast(origin, dir, rp) == nil
end

local function aimPartFor(model, t)
    local name = Config.AIM.Bone
    if name == "Nearest" then
        local best, bestD = nil, math.huge
        local c = getCenter()
        for _, child in ipairs(model:GetChildren()) do
            if child:IsA("BasePart") then
                local sp = toScreen(child.Position)
                if sp then
                    local d = (sp - c).Magnitude
                    if d < bestD then bestD = d; best = child end
                end
            end
        end
        return best
    end
    return model:FindFirstChild(name) or t.head or t.root
end

-- ================= VISUALS ENTRY =================
local function makeEntry()
    if not HasDrawing then return nil end
    local box = newD("Square")
    local label = newD("Text")
    if not box or not label then
        killD(box); killD(label); return nil
    end
    box.Visible = false; box.Thickness = 1.4; box.Filled = false
    box.Color = Color3.fromRGB(255, 255, 255); box.Transparency = 0.95

    label.Visible = false; label.Size = 12; label.Center = true
    label.Outline = true; label.Color = Color3.fromRGB(255, 255, 255)

    local bones = {}
    for i = 1, #BONES do
        local ln = newD("Line")
        if ln then
            ln.Visible = false; ln.Thickness = 1.1
            ln.Color = Color3.fromRGB(235, 235, 235); ln.Transparency = 0.85
            bones[i] = ln
        end
    end
    return { box = box, label = label, bones = bones }
end

local function hideEntry(e)
    if not e then return end
    if e.box then e.box.Visible = false end
    if e.label then e.label.Visible = false end
    if e.bones then for _, b in ipairs(e.bones) do b.Visible = false end end
end

local function anchorBox(cam, root, head)
    local topW = head and (head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.35, 0)) or (root.Position + Vector3.new(0, 3, 0))
    local botW = root.Position - Vector3.new(0, 3.4, 0)
    local sTop, sBot, sMid = toScreen(topW), toScreen(botW), toScreen(root.Position)
    if not sMid then return nil end
    local yT = sTop and sTop.Y or (sMid.Y - 24)
    local yB = sBot and sBot.Y or (sMid.Y + 24)
    local h = math.clamp(math.abs(yB - yT), 10, 900)
    local w = h * 0.55
    local top = math.min(yT, yB)
    return sMid.X - w * 0.5, top, w, h, sMid.X, top + h
end

-- ================= ESP UPDATE (per frame) =================
local function updateESP(cam, vp, center)
    if not HasDrawing then return end
    if not Config.ESP.Master then
        for _, e in pairs(State.Visuals) do hideEntry(e) end
        return
    end

    local active = {}
    local lroot = State.LocalRoot

    for model, t in pairs(State.Targets) do
        local valid = model.Parent ~= nil
            and t.root and t.root.Parent ~= nil
            and t.hum and t.hum.Parent ~= nil
            and t.hum.Health > 0
        if not valid then
            removeTarget(model)
        else
            local allow = (t.isNpc and Config.ESP.NPCs) or ((not t.isNpc) and Config.ESP.Players)
            if allow then
                local dist = lroot and (t.root.Position - lroot.Position).Magnitude or 0
                if dist <= Config.ESP.MaxDist then
                    active[model] = t
                    if not State.Visuals[model] then
                        State.Visuals[model] = makeEntry()
                    end
                end
            end
        end
    end

    for model, e in pairs(State.Visuals) do
        local t = active[model]
        if t and e then
            local x, y, w, h, cx, by = anchorBox(cam, t.root, t.head)
            if x then
                if Config.ESP.Boxes then
                    e.box.Position = Vector2.new(x, y)
                    e.box.Size = Vector2.new(w, h)
                    e.box.Visible = true
                else
                    e.box.Visible = false
                end

                if Config.ESP.Names or Config.ESP.Distance or Config.ESP.Health then
                    local dist = lroot and math.floor((t.root.Position - lroot.Position).Magnitude) or 0
                    local parts = {}
                    if Config.ESP.Names then
                        table.insert(parts, (t.isNpc and "[NPC] " or "") .. t.name)
                    end
                    if Config.ESP.Distance then table.insert(parts, "[" .. dist .. "m]") end
                    if Config.ESP.Health then table.insert(parts, "HP: " .. math.floor(t.hum.Health)) end
                    e.label.Text = table.concat(parts, " ")
                    e.label.Position = Vector2.new(cx, y - 14)
                    e.label.Visible = true
                else
                    e.label.Visible = false
                end

                if Config.ESP.Skeletons and t.bones then
                    for i, pair in ipairs(t.bones) do
                        local ln = e.bones[i]
                        if ln then
                            local a = toScreen(pair[1].Position)
                            local b = toScreen(pair[2].Position)
                            if a and b then
                                ln.From = a; ln.To = b; ln.Visible = true
                            else
                                ln.Visible = false
                            end
                        end
                    end
                    for j = #t.bones + 1, #e.bones do e.bones[j].Visible = false end
                else
                    for _, b in ipairs(e.bones) do b.Visible = false end
                end
            else
                hideEntry(e)
            end
        else
            if e then hideEntry(e) end
            removeTarget(model)
        end
    end
end

-- ================= AIMBOT =================
local function stepAim(cam, center)
    if not Config.AIM.Enabled then return end
    local lroot = State.LocalRoot
    if not lroot or not lroot.Parent then return end

    local bestPart, bestScore = nil, math.huge

    for model, t in pairs(State.Targets) do
        local valid = model.Parent ~= nil
            and t.root and t.root.Parent ~= nil
            and t.hum and t.hum.Parent ~= nil
            and t.hum.Health > 0
        if not valid then
            removeTarget(model)
        else
            local allow = (t.isNpc and Config.AIM.NPCs) or ((not t.isNpc) and Config.AIM.Players)
            if allow then
                if not t.isNpc then
                    local plr = Players:GetPlayerFromCharacter(model)
                    if plr and sameTeam(plr) then allow = false end
                end
            end
            if allow then
                local dist = (t.root.Position - lroot.Position).Magnitude
                if dist <= Config.AIM.MaxDist then
                    local part = aimPartFor(model, t)
                    if part and part:IsA("BasePart") then
                        local sp = toScreen(part.Position)
                        if sp then
                            local fovD = (sp - center).Magnitude
                            if fovD <= Config.AIM.FOV and wallVisible(model, part.Position) then
                                local score = (Config.AIM.Priority == "Distance") and dist or fovD
                                if score < bestScore then
                                    bestScore = score
                                    bestPart = part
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
        local alpha = math.clamp(1 - Config.AIM.Smooth, 0.05, 1)
        cam.CFrame = cam.CFrame:Lerp(desired, alpha)
    end
end

-- ================= MAIN LOOP =================
track(RunService.RenderStepped:Connect(function(dt)
    if not State.Running then return end

    State._fpsAcc += dt
    State._fpsFrames += 1
    if State._fpsAcc >= 0.25 then
        State.FPS = math.max(1, math.floor(State._fpsFrames / State._fpsAcc + 0.5))
        State._fpsAcc = 0
        State._fpsFrames = 0
    end
    WmText.Text = string.format("%d FPS | %s %s", State.FPS, Config.Brand, Config.Version)

    local cam = Workspace.CurrentCamera
    if cam ~= Camera then Camera = cam end
    if not Camera then
        if fovCircle then fovCircle.Visible = false end
        return
    end

    local vp = Camera.ViewportSize
    local center = getCenter()
    State.LastCenter = center

    if fovCircle then
        fovCircle.Position = center
        fovCircle.Radius = Config.AIM.FOV
        fovCircle.Visible = Config.AIM.ShowFOV and Config.AIM.Enabled
    end

    if LP.Character ~= State.LocalChar then
        refreshLocal(LP.Character)
    end

    stepAim(Camera, center)
    updateESP(Camera, vp, center)
end))

-- ================= CLEANUP =================
local function cleanup()
    if not State.Running then return end
    State.Running = false

    for _, c in ipairs(State.Conns) do
        if c and c.Connected then c:Disconnect() end
    end
    table.clear(State.Conns)

    for model in pairs(State.Visuals) do removeTarget(model) end
    table.clear(State.Visuals)
    table.clear(State.Targets)

    if fovCircle then
        killD(fovCircle); fovCircle = nil
    end
    if GUI then GUI:Destroy() end
end

if type(getgenv) == "function" then
    getgenv().PynyxDLC_Cleanup = cleanup
end
track(GUI.Destroying:Connect(cleanup))

print("[PynyxDLC] V21 Mobile Only loaded")
