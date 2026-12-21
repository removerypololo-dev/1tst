--[[
    [FPS] Одно касание — ESP/WallHack + компактное меню (2 тапа)
    v0.2
]]

local Config = {
    ESP = {
        Enabled = true,
        Box     = true,
        Name    = true,
        Health  = true,
        MaxDist = 0, -- 0 = вся карта, без лимита
    },
    Menu = {
        Key    = Enum.KeyCode.RightShift,
        Window = 0.4,
    },
}

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local Workspace        = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer      = Players.LocalPlayer
local Camera           = Workspace.CurrentCamera

local DrawingLib = (typeof and typeof(Drawing) == "table" and Drawing)
                or rawget(_G, "Drawing") or nil

local function newD(class)
    if not DrawingLib then return nil end
    local ok, obj = pcall(DrawingLib.new, class)
    if ok and obj then obj.Visible = false; return obj end
    return nil
end

local function w2s(pos)
    if not Camera then return nil end
    local ok, sp, on = pcall(Camera.WorldToViewportPoint, Camera, pos)
    if ok and on then return sp end
    return nil
end

local function getChar(plr)
    local c = plr.Character
    if not c then return nil end
    local root = c:FindFirstChild("HumanoidRootPart")
    local hum  = c:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return nil end
    return c, root, hum
end

-- ================= ESP =================
local State = {}

local function ensure(plr)
    if State[plr] then return State[plr] end
    local t = {
        box = newD("Square"),
        name = newD("Text"),
        hpBg = newD("Square"),
        hpFg = newD("Square"),
    }
    if t.box then t.box.Thickness = 1; t.box.Color = Color3.fromRGB(0,255,0) end
    if t.name then t.name.Size = 13; t.name.Center = true; t.name.Outline = true; t.name.Color = Color3.fromRGB(255,255,255) end
    if t.hpBg then t.hpBg.Color = Color3.fromRGB(0,0,0) end
    if t.hpFg then t.hpFg.Color = Color3.fromRGB(0,255,0) end
    State[plr] = t
    return t
end

local function hide(t)
    for _, o in pairs(t) do if o then o.Visible = false end end
end

local function draw(plr, t)
    if not Config.ESP.Enabled then hide(t); return end
    local c, root, hum = getChar(plr)
    if not c then hide(t); return end
    local head = c:FindFirstChild("Head")
    if not head then hide(t); return end

    local top = head.Position + Vector3.new(0, 0.5, 0)
    local bot = root.Position - Vector3.new(0, 2.5, 0)
    local sTop, sBot = w2s(top), w2s(bot)
    if not sTop or not sBot then hide(t); return end

    local h = math.abs(sBot.Y - sTop.Y)
    local w = h * 0.55
    local x = sTop.X - w/2
    local y = sTop.Y

    if Config.ESP.Box and t.box then
        t.box.Visible = true
        t.box.Position = Vector2.new(x, y)
        t.box.Size = Vector2.new(w, h)
    elseif t.box then t.box.Visible = false end

    if Config.ESP.Name and t.name then
        t.name.Visible = true
        t.name.Position = Vector2.new(sTop.X, y - 15)
        t.name.Text = plr.DisplayName or plr.Name
    elseif t.name then t.name.Visible = false end

    if Config.ESP.Health and t.hpBg and t.hpFg then
        local hp = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        t.hpBg.Visible = true; t.hpBg.Position = Vector2.new(x - 5, y); t.hpBg.Size = Vector2.new(3, h)
        t.hpFg.Visible = true; t.hpFg.Position = Vector2.new(x - 5, y + h*(1-hp)); t.hpFg.Size = Vector2.new(3, h*hp)
        t.hpFg.Color = Color3.fromRGB(math.floor(255*(1-hp)), math.floor(255*hp), 0)
    elseif t.hpBg then
        t.hpBg.Visible = false
        if t.hpFg then t.hpFg.Visible = false end
    end
end

local function runESP()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            draw(plr, ensure(plr))
        end
    end
end

-- ================= МЕНЮ (полоска справа вверху, 2 тапа) =================
local Menu = { open = false, bar = nil, label = nil }

local function buildMenu()
    if not DrawingLib then
        warn("[main] Drawing API недоступен — меню/ESP не отрисуются.")
        return
    end
    local vs = Camera.ViewportSize
    Menu.bar = newD("Square")
    Menu.bar.Visible = true
    Menu.bar.Position = Vector2.new(vs.X - 150, 8)
    Menu.bar.Size = Vector2.new(140, 26)
    Menu.bar.Color = Color3.fromRGB(25, 25, 30)
    Menu.bar.Thickness = 1
    Menu.bar.Transparency = 0.15

    Menu.label = newD("Text")
    Menu.label.Visible = true
    Menu.label.Position = Vector2.new(vs.X - 142, 14)
    Menu.label.Text = "ESP: ON"
    Menu.label.Size = 14
    Menu.label.Color = Color3.fromRGB(255, 255, 255)
    Menu.label.Outline = true
end

local function refreshMenu()
    if not Menu.bar then return end
    Menu.bar.Visible = Menu.open
    Menu.label.Visible = Menu.open
    if Menu.label then
        Menu.label.Text = "ESP: " .. (Config.ESP.Enabled and "ON" or "OFF")
    end
end

local function toggleESP()
    Config.ESP.Enabled = not Config.ESP.Enabled
    refreshMenu()
end

local function toggleMenu()
    Menu.open = not Menu.open
    refreshMenu()
end

-- Двойной тап по экрану
local lastTap = 0
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.Touch then
        local now = tick()
        if now - lastTap <= Config.Menu.Window then
            toggleMenu()
            lastTap = 0
        else
            lastTap = now
        end
    elseif input.KeyCode == Config.Menu.Key then
        toggleMenu()
    end
end)

-- Тап по самой полоске (если открыта) — переключить ESP
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.Touch and Menu.open and Menu.bar then
        local p = input.Position
        local pos = Menu.bar.Position
        local sz  = Menu.bar.Size
        if p.X >= pos.X and p.X <= pos.X + sz.X and p.Y >= pos.Y and p.Y <= pos.Y + sz.Y then
            toggleESP()
        end
    end
end)

-- ================= LOOP =================
buildMenu()
refreshMenu()

RunService.RenderStepped:Connect(function()
    local ok, err = pcall(runESP)
    if not ok then warn("[ESP] " .. tostring(err)) end
end)

print("[main] v0.2 loaded — ESP/WallHack (full map) + menu 2-tap")
