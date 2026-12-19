--[[
    ZEN HUB - ZenHub_UI.lua  (FILE GIAO DIỆN - LIQUID GLASS)
    Gộp: Theme + Components + LiquidGlass (giao diện Khanhly Liquid Glass) + phần dựng cửa sổ / tab Giao Diện.
    Tương thích API ZenUI nên file chức năng (ZenHub_Features.lua) dùng được ngay.
    Đăng ký vào getgenv().__ZEN_UI. Có thể đưa lên GitHub rồi nạp bằng:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/ZenHub_UI.lua"))()
]]
local __ZEN_DEFS, __ZEN_CACHE = {}, {}
local function __define(name, fn) __ZEN_DEFS[name] = fn end
local function __require(name)
    local c = __ZEN_CACHE[name]
    if c == nil then
        local def = __ZEN_DEFS[name]
        if not def then error("Module not bundled: " .. tostring(name)) end
        c = def()
        __ZEN_CACHE[name] = c
    end
    return c
end


-- ======================================================================
-- MODULE: Theme
-- ======================================================================
__define("Theme", function()
--[[
    ZEN AUTO COMBO - Theme.lua
    Trách nhiệm: Bảng màu & token giao diện Modern Dark Mode (độ tương phản cao, tối giản):
    Main #11131A, Sidebar/TopBar #0D0F14, Card #1A1D26, Border #2A2F3D, Indigo #6366F1, Emerald #34D399.
]]

local Theme = {}

Theme.Name = "ZenModernDark"

Theme.Colors = {
    -- Core Modern Dark Backgrounds
    Obsidian      = Color3.fromRGB(17, 19, 26),
    WindowBg      = Color3.fromRGB(17, 19, 26),
    SidebarBg     = Color3.fromRGB(13, 15, 20),
    TopBarBg      = Color3.fromRGB(13, 15, 20),
    CardBg        = Color3.fromRGB(26, 29, 38),
    CardHoverBg   = Color3.fromRGB(32, 36, 48),
    CardActiveBg  = Color3.fromRGB(30, 27, 75),
    BadgeBg       = Color3.fromRGB(26, 29, 38),
    InputBg       = Color3.fromRGB(13, 15, 20),
    PopupBg       = Color3.fromRGB(17, 19, 26),

    -- Accents (Indigo + Cyan + Emerald)
    Accent        = Color3.fromRGB(99, 102, 241),
    AccentLight   = Color3.fromRGB(129, 140, 248),
    AccentPink    = Color3.fromRGB(99, 102, 241),
    AccentDark    = Color3.fromRGB(30, 27, 75),
    AccentGlow    = Color3.fromRGB(165, 180, 252),
    Cyan          = Color3.fromRGB(52, 211, 153),
    CyanMuted     = Color3.fromRGB(16, 185, 129),

    -- Borders & Dividers
    Border        = Color3.fromRGB(42, 47, 61),
    BorderHover   = Color3.fromRGB(75, 85, 99),
    BorderBright  = Color3.fromRGB(99, 102, 241),
    RimTopLeft    = Color3.fromRGB(42, 47, 61),
    RimBotRight   = Color3.fromRGB(42, 47, 61),
    GlossWhite    = Color3.fromRGB(255, 255, 255),
    Divider       = Color3.fromRGB(30, 34, 46),

    -- Text (High Contrast)
    TextPrimary   = Color3.fromRGB(248, 250, 252),
    TextSecondary = Color3.fromRGB(148, 163, 184),
    TextMuted     = Color3.fromRGB(148, 163, 184),

    -- Status & Controls
    Success       = Color3.fromRGB(52, 211, 153),
    Warning       = Color3.fromRGB(245, 158, 11),
    Danger        = Color3.fromRGB(252, 165, 165),
    DangerBg      = Color3.fromRGB(42, 21, 25),
    DangerBorder  = Color3.fromRGB(127, 29, 29),
    DangerHover   = Color3.fromRGB(58, 26, 31),
    ToggleOff     = Color3.fromRGB(42, 47, 61),
    Knob          = Color3.fromRGB(248, 250, 252),

    -- Backward-compat aliases
    Background    = Color3.fromRGB(17, 19, 26),
    Main          = Color3.fromRGB(26, 29, 38),
    Outline       = Color3.fromRGB(42, 47, 61),
    Font          = Color3.fromRGB(248, 250, 252),
}

Theme.Transparency = {
    Window  = 0.08,
    Sidebar = 0.00,
    TopBar  = 0.00,
    Card    = 0.00,
    Popup   = 0.04,
    Border  = 0.00,
}

Theme.Radius = {
    Window  = UDim.new(0, 10),
    Card    = UDim.new(0, 6),
    Control = UDim.new(0, 6),
    Small   = UDim.new(0, 6),
    Pill    = UDim.new(1, 0),
}

Theme.Fonts = {
    Bold     = Enum.Font.GothamBold,
    SemiBold = Enum.Font.GothamSemibold,
    Medium   = Enum.Font.GothamMedium,
    Regular  = Enum.Font.GothamMedium,
    Mono     = Enum.Font.Code,
}

Theme.Gradients = {
    WindowGlass = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(17, 19, 26)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(17, 19, 26)),
    }),
    RimStroke = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 47, 61)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(42, 47, 61)),
    }),
    AccentPurple = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(99, 102, 241)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(99, 102, 241)),
    }),
    AccentViolet = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(99, 102, 241)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(99, 102, 241)),
    }),
    AccentCyan = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(99, 102, 241)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(52, 211, 153)),
    }),
    RingGlow = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(99, 102, 241)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 180, 252)),
    }),
    BannerCard = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 29, 38)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 25, 34)),
    }),
}

Theme.Tweens = {
    Fast     = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Liquid   = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Smooth   = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Spring   = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    SlowFade = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    Linear   = TweenInfo.new(0.20, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
}

function Theme.GetPalette()
    return {
        Colors = Theme.Colors,
        Transparency = Theme.Transparency,
        Radius = Theme.Radius,
        Fonts = Theme.Fonts,
        Gradients = Theme.Gradients,
        Tweens = Theme.Tweens,
    }
end

function Theme.ApplyZenTheme(Library, Core)
    if not Library then
        return false
    end
    local function apply()
        if type(Library.SetTheme) == "function" then
            Library:SetTheme(Theme.GetPalette())
        end
        if Core and type(Core.TrackInstance) == "function" and Library.ScreenGui then
            Core.TrackInstance(Library.ScreenGui)
        end
    end
    if Core and type(Core.SafeCall) == "function" then
        return Core.SafeCall("Theme.ApplyZenTheme", apply)
    end
    return pcall(apply)
end

Theme.ApplyLinoriaTheme = Theme.ApplyZenTheme

return Theme
end)

-- ======================================================================
-- MODULE: Components
-- ======================================================================
__define("Components", function()
--[[
    ZEN AUTO COMBO - Components.lua
    Trách nhiệm: Lớp adapter thống nhất chuyển toàn bộ control sang ZenUI (pure-Luau Dark Glassmorphic UI),
    giữ nguyên chữ ký gọi và toàn bộ callback nghiệp vụ cho 6 module chức năng.
]]

local Components = {}

local function resolveTarget(tabOrProxy)
    if type(tabOrProxy) == "table" and tabOrProxy._container then
        return tabOrProxy._container
    end
    return tabOrProxy
end

function Components.Notify(Library, Core, title, content, duration, _icon)
    if not Library or type(Library.Notify) ~= "function" then
        return
    end
    Core.SafeCall("Components.Notify", function()
        Library:Notify(tostring(title or ""), tostring(content or ""), tonumber(duration) or 4)
    end)
end

function Components.Section(tabOrProxy, Core, title)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Section", function()
        return target:AddSection(tostring(title or "MỤC"))
    end)
    return ok and obj or nil
end

function Components.Divider(tabOrProxy, Core, _title)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Divider", function()
        return target:AddDivider()
    end)
    return ok and obj or nil
end

function Components.Label(tabOrProxy, Core, text)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Label", function()
        return target:AddLabel(tostring(text or ""))
    end)
    return ok and obj or nil
end

function Components.Paragraph(tabOrProxy, Core, title, desc)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Paragraph", function()
        return target:AddParagraph(tostring(title or ""), tostring(desc or ""))
    end)
    return ok and obj or nil
end

function Components.UpdateParagraph(paragraphObj, Core, title, desc)
    if not paragraphObj then
        return
    end
    Core.SafeCall("Components.UpdateParagraph", function()
        if type(paragraphObj.Update) == "function" then
            paragraphObj:Update(tostring(title or ""), tostring(desc or ""))
        elseif type(paragraphObj.SetText) == "function" then
            local fullText = (desc and #tostring(desc) > 0)
                and (tostring(title or "") .. "\n" .. tostring(desc))
                or tostring(title or "")
            paragraphObj:SetText(fullText)
        end
    end)
end

function Components.DualButtons(tabOrProxy, Core, leftSpec, rightSpec)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.DualButtons", function()
        local leftTitle = tostring((leftSpec and (leftSpec.Text or leftSpec.Title)) or "Trái")
        local rightTitle = tostring((rightSpec and (rightSpec.Text or rightSpec.Title)) or "Phải")
        local leftCb = leftSpec and leftSpec.Callback
        local rightCb = rightSpec and rightSpec.Callback
        return target:AddDualButtons({
            Left = {
                Text = leftTitle,
                Desc = tostring((leftSpec and leftSpec.Desc) or ""),
                Callback = function()
                    if type(leftCb) == "function" then
                        Core.SafeCall("Button:" .. leftTitle, leftCb)
                    end
                end,
            },
            Right = {
                Text = rightTitle,
                Desc = tostring((rightSpec and rightSpec.Desc) or ""),
                Callback = function()
                    if type(rightCb) == "function" then
                        Core.SafeCall("Button:" .. rightTitle, rightCb)
                    end
                end,
            },
        })
    end)
    return ok and obj or nil
end

function Components.Button(tabOrProxy, Core, title, desc, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Button", function()
        return target:AddButton(tostring(title or "Nút bấm"), tostring(desc or ""), function()
            Core.SafeCall("Button:" .. tostring(title), callback)
        end)
    end)
    return ok and obj or nil
end

function Components.Toggle(tabOrProxy, Core, title, desc, defaultValue, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Toggle", function()
        return target:AddToggle(tostring(title or "Bật/Tắt"), tostring(desc or ""), defaultValue == true, function(val)
            Core.SafeCall("Toggle:" .. tostring(title), callback, val)
        end)
    end)
    return ok and obj or nil
end

function Components.Dropdown(tabOrProxy, Core, title, desc, values, defaultValue, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Dropdown", function()
        return target:AddDropdown(tostring(title or "Danh sách"), tostring(desc or ""), values or {}, defaultValue, function(val)
            Core.SafeCall("Dropdown:" .. tostring(title), callback, val)
        end)
    end)
    return ok and obj or nil
end

function Components.Slider(tabOrProxy, Core, title, desc, minVal, maxVal, defaultVal, step, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Slider", function()
        return target:AddSlider(
            tostring(title or "Thanh trượt"),
            tostring(desc or ""),
            minVal or 0,
            maxVal or 100,
            defaultVal or minVal or 0,
            step or 1,
            function(val)
                Core.SafeCall("Slider:" .. tostring(title), callback, val)
            end
        )
    end)
    return ok and obj or nil
end

function Components.Input(tabOrProxy, Core, title, desc, placeholder, defaultVal, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Input", function()
        return target:AddInput(
            tostring(title or "Ô nhập"),
            tostring(desc or ""),
            tostring(placeholder or ""),
            tostring(defaultVal or ""),
            function(val)
                Core.SafeCall("Input:" .. tostring(title), callback, val)
            end
        )
    end)
    return ok and obj or nil
end

function Components.Keybind(tabOrProxy, Core, title, desc, defaultKey, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Keybind", function()
        return target:AddKeybind(tostring(title or "Phím tắt"), tostring(desc or ""), tostring(defaultKey or "Insert"), function(key)
            Core.SafeCall("Keybind:" .. tostring(title), callback, key)
        end)
    end)
    return ok and obj or nil
end

return Components
end)

-- ======================================================================
-- MODULE: LiquidGlass
-- ======================================================================
__define("LiquidGlass", function()
--[[
    LIQUID GLASS LIBRARY (tương thích API ZenUI)
    Dựa trên giao diện Khanhly Liquid Glass: kính mờ + spring + Dynamic Island notify.
    API: Lib:CreateWindow -> Window:AddTab -> Tab:AddSection/AddToggle/AddSlider/AddDropdown/AddInput/AddKeybind/...
]]
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")

local Lib = { Windows = {}, ScreenGui = nil }
local CFG = { NativeBlur = true }

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local white, muted = C(246, 248, 255), C(164, 177, 199)
local DEFAULT_ACCENT = C(132, 190, 255)
local accent = DEFAULT_ACCENT
local accentUsers = {}

local function useAccent(inst, prop)
    table.insert(accentUsers, { inst, prop })
    inst[prop] = accent
end
local function setAccent(col)
    accent = col or DEFAULT_ACCENT
    for i = #accentUsers, 1, -1 do
        local u = accentUsers[i]
        if u[1] and u[1].Parent then
            u[1][u[2]] = accent
        else
            table.remove(accentUsers, i)
        end
    end
end

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end
local function pos(x, y) return UDim2.fromOffset(x, y) end
local function round(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, color, tr, th)
    return new("UIStroke", { Color = color, Transparency = tr, Thickness = th or 1 }, o)
end
local function text(parent, s, props)
    local p = {
        BackgroundTransparency = 1, Text = s, TextColor3 = white, TextSize = 13,
        Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }
    for k, v in pairs(props or {}) do p[k] = v end
    return new("TextLabel", p, parent)
end

local icons = {
    dashboard = 139929981863901, settings = 80758916183665, bell = 97392696311902,
    image = 112751259236831, next = 92473583511724, close = 110786993356448,
    minus = 118026365011536, expand = 73085922906397, refresh = 138133190015277,
    activity = 94212016861936, play = 135609604299893, sparkles = 138635884129147,
    check = 93898873302694, sliders = 85538382643347, arrow = 113692007244654,
}
local function icon(parent, name, x, y, size, color)
    if not icons[name] then return nil end
    return new("ImageLabel", {
        Position = pos(x, y), Size = pos(size, size), BackgroundTransparency = 1,
        Image = "rbxassetid://" .. icons[name], ImageColor3 = color or white, ScaleType = Enum.ScaleType.Fit,
    }, parent)
end

-- Spring giải tích, giữ vận tốc khi đổi đích
local function spring(x, z, w) return { x = x, v = 0, t = x, z = z or .8, w = w or 24 } end
local function step(s, dt)
    local x, v, w, z = s.x - s.t, s.v, s.w, s.z
    if z >= .999 then
        local j = v + w * x
        local e = math.exp(-w * dt)
        s.x = s.t + (x + j * dt) * e
        s.v = (v - w * j * dt) * e
    else
        local d = w * math.sqrt(1 - z * z)
        local e = math.exp(-z * w * dt)
        local c, b = math.cos(d * dt), math.sin(d * dt)
        s.x = s.t + e * (x * c + (v + z * w * x) / d * b)
        s.v = e * (v * c - (z * w * v + w * w * x) / d * b)
    end
    if math.abs(s.x - s.t) < .0005 and math.abs(s.v) < .005 then s.x = s.t; s.v = 0 end
    return s.x
end
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function mix(a, b, t) return a + (b - a) * t end

-- ============================================================================
-- Trạng thái dùng chung
-- ============================================================================
local S = { gui = nil, root = nil, conns = {}, anims = {}, updaters = {}, alive = false }

local function onc(sig, fn)
    local c = sig:Connect(fn)
    table.insert(S.conns, c)
    return c
end
local function cardConn(card, sig, fn)
    local c = sig:Connect(fn)
    card.Destroying:Connect(function() pcall(function() c:Disconnect() end) end)
    return c
end

local function resolveParent()
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local lp = Players.LocalPlayer
    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    return pg or game:GetService("CoreGui")
end

-- Lớp kính: nền + stroke + gradient + shine + blur gốc
local function glass(parent, x, y, w, h, r, alpha, blur)
    local o = new("Frame", {
        Position = pos(x, y), Size = pos(w, h), BackgroundColor3 = C(20, 26, 39),
        BackgroundTransparency = alpha, BorderSizePixel = 0,
    }, parent)
    round(o, r)
    stroke(o, C(198, 221, 255), .76, 1)
    new("UIGradient", { Rotation = 125, Color = ColorSequence.new(C(132, 153, 184), C(29, 38, 56)) }, o)
    new("ImageLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "rbxassetid://131126436897551",
        ImageColor3 = white, ImageTransparency = .85, ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(512, 512, 512, 512), SliceScale = r / 310,
    }, o)
    if blur and CFG.NativeBlur then
        local b
        local ok = pcall(function()
            b = Instance.new("UIBlur")
            b.Strength = Enum.UIBlurStrength.Medium
            b.Color = C(255, 255, 255)
            b.Transparency = .3
            b.Parent = o
        end)
        if not ok then
            if b then b:Destroy() end
            o.BackgroundTransparency = math.min(alpha, .18)
        end
    end
    return o
end

local function pressable(btn, target)
    local sc = new("UIScale", { Scale = 1 }, btn)
    local sp = spring(1, .72, 30)
    table.insert(S.anims, { scale = sc, s = sp, inst = btn })
    cardConn(btn, btn.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            sp.t = target or .96
        end
    end)
    cardConn(btn, btn.InputEnded, function() sp.t = 1 end)
    cardConn(btn, btn.MouseLeave, function() sp.t = 1 end)
    return sp
end

-- Nút kiểu Liquid Glass (dùng cho thanh trên)
local function button(parent, label, iconName, x, y, w, h, fn, primary)
    local b = new("TextButton", {
        Position = pos(x, y), Size = pos(w, h), Text = "", AutoButtonColor = false,
        BackgroundColor3 = primary and C(205, 225, 255) or C(99, 123, 155),
        BackgroundTransparency = primary and .05 or .73, BorderSizePixel = 0,
    }, parent)
    round(b, 11)
    local sp = pressable(b, .94)
    local col = primary and C(20, 35, 55) or white
    if iconName then icon(b, iconName, 10, (h - 16) / 2, 16, col) end
    if label ~= "" then
        text(b, label, {
            Position = pos(iconName and 33 or 10, 0), Size = pos(w - (iconName and 37 or 15), h),
            TextSize = 12, TextColor3 = col, Font = Enum.Font.GothamBold,
        })
    end
    cardConn(b, b.Activated, function() sp.t = 1; if fn then fn() end end)
    return b
end

-- ============================================================================
-- GUI gốc + Dynamic Island notify + vòng lặp RenderStepped
-- ============================================================================
local notifyImpl

local function ensureGui()
    if S.gui and S.gui.Parent then return end
    local parent = resolveParent()
    local old = parent:FindFirstChild("ZenLiquidGlass")
    if old then old:Destroy() end
    S.alive = true
    S.gui = new("ScreenGui", {
        Name = "ZenLiquidGlass", ResetOnSpawn = false, IgnoreGuiInset = false,
        DisplayOrder = 100, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, parent)
    S.root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, S.gui)
    Lib.ScreenGui = S.gui
    local root = S.root

    -- Notify (Dynamic Island)
    local ns = new("Frame", {
        AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(.5, 0, 0, -40), Size = pos(28, 28),
        BackgroundColor3 = C(19, 24, 35), BackgroundTransparency = .08, BorderSizePixel = 0,
        Visible = false, ZIndex = 30, ClipsDescendants = true,
    }, root)
    round(ns, 999)
    stroke(ns, C(194, 218, 255), .6, 1)
    local ni = icon(ns, "bell", 18, 16, 22, accent)
    local nt = text(ns, "", { Position = pos(52, 9), Size = pos(252, 23), TextSize = 14, Font = Enum.Font.GothamBold })
    local nd = text(ns, "", { Position = pos(52, 33), Size = pos(252, 20), TextSize = 11, TextColor3 = muted })
    local trail = {}
    for i = 1, 12 do
        local o = new("Frame", {
            Position = pos(0, 0), Size = pos(1, 1), BackgroundColor3 = C(19, 24, 35),
            BackgroundTransparency = .12, BorderSizePixel = 0, AnchorPoint = Vector2.new(.5, .5),
            ZIndex = 29, Visible = false,
        }, root)
        round(o, 999)
        trail[i] = { o = o, y = -40 }
    end
    local ny, nw, nh = spring(-45, .78, 18), spring(28, .72, 22), spring(28, .78, 22)
    local state, clock, queue, lastY, cur = "idle", 0, {}, -45, nil

    local function begin(msg)
        cur = msg
        ns.Visible = true
        nt.Text = msg[1]; nd.Text = msg[2]
        ny.x = -45; ny.v = 0; ny.t = root.AbsoluteSize.Y * .40
        nw.x = 28; nw.v = 0; nw.t = 28
        nh.x = 28; nh.v = 0; nh.t = 28
        lastY = -45
        for _, t in ipairs(trail) do t.y = -45 end
        state = "fall"; clock = 0
    end
    notifyImpl = function(title, content, duration)
        if #queue < 5 then
            table.insert(queue, { tostring(title or ""), tostring(content or ""), tonumber(duration) or 2.4 })
        end
        if state == "idle" and #queue > 0 then begin(table.remove(queue, 1)) end
    end

    local function updateNotify(dt, d, vp)
        if state == "idle" then return end
        clock += dt
        local center = vp.Y * .40
        local width = math.min(330, vp.X - 20)
        local hold = (cur and cur[3]) or 2.4
        if state == "fall" then
            ny.t = center
            if clock > .40 then state = "expand"; clock = 0; nw.t = width; nh.t = 68 end
        elseif state == "expand" then
            ny.t = center
            if clock > .42 then state = "hold"; clock = 0 end
        elseif state == "hold" then
            ny.t = center
            if clock > hold then state = "collapse"; clock = 0; nw.t = 28; nh.t = 28 end
        elseif state == "collapse" then
            ny.t = center
            if clock > .36 then state = "shoot"; clock = 0; ny.t = -65 end
        elseif state == "shoot" and clock > .65 then
            state = "idle"; ns.Visible = false
            for _, t in ipairs(trail) do t.o.Visible = false end
            if #queue > 0 then begin(table.remove(queue, 1)) end
            return
        end
        if state == "expand" or state == "hold" then nw.t = width end
        local y = step(ny, d)
        local w = math.max(1, step(nw, d))
        local h = math.max(1, step(nh, d))
        local speed = (y - lastY) / math.max(d, .001)
        lastY = y
        local moving = state == "fall" or state == "shoot"
        local stretch = moving and math.min(math.abs(speed) / 1700, .35) or 0
        ns.Position = UDim2.new(.5, 0, 0, y)
        ns.Size = pos(w * (1 - stretch * .25), h * (1 + stretch))
        local opacity = smooth((w - 100) / 170)
        if ni then ni.ImageTransparency = 1 - opacity end
        nt.TextTransparency = 1 - opacity
        nd.TextTransparency = 1 - opacity
        local prev = y
        for i, t in ipairs(trail) do
            t.y = mix(t.y, prev, 1 - math.exp(-(35 - i * .8) * d))
            prev = t.y
            local r = math.max(1, 12 * (1 - i / 13) * math.min(math.abs(speed) / 350, 1))
            t.o.Visible = moving and r > 1.5 and math.abs(t.y - y) > 4
            t.o.Position = UDim2.new(.5, 0, 0, t.y)
            t.o.Size = pos(r * 2, r * 2)
        end
    end

    onc(Run.RenderStepped, function(dt)
        local d = math.min(dt, .1)
        local vp = root.AbsoluteSize
        if vp.X < 1 or vp.Y < 1 then return end
        for i = #S.anims, 1, -1 do
            local a = S.anims[i]
            if a.inst and not a.inst.Parent then
                table.remove(S.anims, i)
            elseif a.update then
                a.update(d)
            else
                a.scale.Scale = step(a.s, d)
            end
        end
        for i = #S.updaters, 1, -1 do
            local ok, remove = pcall(S.updaters[i], dt, d, vp)
            if not ok or remove then table.remove(S.updaters, i) end
        end
        updateNotify(dt, d, vp)
    end)

    onc(S.gui.Destroying, function()
        S.alive = false
        for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
        table.clear(S.conns)
        table.clear(S.anims)
        table.clear(S.updaters)
        S.gui = nil; S.root = nil; Lib.ScreenGui = nil
    end)
end

-- ============================================================================
-- Thẻ điều khiển (container methods dùng chung cho Tab)
-- ============================================================================
local function resolveKeyCode(k)
    if typeof(k) == "EnumItem" and k.EnumType == Enum.KeyCode then return k end
    if type(k) == "string" and #k > 0 then
        local ok, kc = pcall(function() return Enum.KeyCode[k] end)
        if ok and kc then return kc end
    end
    return nil
end

local function baseCard(scroll, h)
    local card = new("Frame", {
        Size = h and UDim2.new(1, 0, 0, h) or UDim2.new(1, 0, 0, 0),
        AutomaticSize = h and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
        BackgroundColor3 = C(28, 36, 54), BackgroundTransparency = .55, BorderSizePixel = 0,
    }, scroll)
    round(card, 12)
    stroke(card, C(198, 221, 255), .82, 1)
    new("UIGradient", { Rotation = 125, Color = ColorSequence.new(C(70, 88, 118), C(30, 40, 60)) }, card)
    return card
end

local function attach(obj, scroll)
    function obj:GetContainer() return scroll end

    function obj:ClearDynamicCards()
        for _, child in ipairs(scroll:GetChildren()) do
            if child:GetAttribute("ZenDynamic") then child:Destroy() end
        end
    end

    function obj:AddSection(title)
        local f = new("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 }, scroll)
        local bar = new("Frame", { Position = pos(2, 8), Size = pos(3, 12), BorderSizePixel = 0 }, f)
        round(bar, 2)
        useAccent(bar, "BackgroundColor3")
        text(f, string.upper(tostring(title or "")), {
            Position = pos(12, 0), Size = UDim2.new(1, -12, 1, 0), TextSize = 11,
            TextColor3 = muted, Font = Enum.Font.GothamBold,
        })
        return { Frame = f, Destroy = function() f:Destroy() end }
    end

    function obj:AddDivider()
        local f = new("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundTransparency = 1 }, scroll)
        new("Frame", {
            AnchorPoint = Vector2.new(0, .5), Position = UDim2.new(0, 0, .5, 0), Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = C(198, 221, 255), BackgroundTransparency = .85, BorderSizePixel = 0,
        }, f)
        return { Frame = f, Destroy = function() f:Destroy() end }
    end

    function obj:AddLabel(txt)
        local lbl = text(scroll, tostring(txt or ""), {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None, TextColor3 = muted, TextSize = 12,
        })
        new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) }, lbl)
        local o = { Frame = lbl }
        function o:SetText(t) lbl.Text = tostring(t or "") end
        o.Set = o.SetText
        function o:Destroy() lbl:Destroy() end
        return o
    end

    function obj:AddParagraph(titleOrOpts, desc)
        local title, body = titleOrOpts, desc
        if type(titleOrOpts) == "table" then title = titleOrOpts.Title; body = titleOrOpts.Desc or titleOrOpts.Content end
        local card = baseCard(scroll, nil)
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
            PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
        }, card)
        new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, card)
        local tl = text(card, tostring(title or ""), {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None, Font = Enum.Font.GothamBold, TextSize = 13, LayoutOrder = 1,
        })
        local dl = text(card, tostring(body or ""), {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None, TextColor3 = muted, TextSize = 11, LayoutOrder = 2,
        })
        local function sync()
            tl.Visible = #tl.Text > 0
            dl.Visible = #dl.Text > 0
        end
        sync()
        local o = { Frame = card }
        function o:Update(t, d) tl.Text = tostring(t or ""); dl.Text = tostring(d or ""); sync() end
        function o:SetTitle(t) tl.Text = tostring(t or ""); sync() end
        function o:SetDesc(d) dl.Text = tostring(d or ""); sync() end
        function o:SetText(full)
            local s = tostring(full or "")
            local nl = s:find("\n", 1, true)
            if nl then tl.Text = s:sub(1, nl - 1); dl.Text = s:sub(nl + 1) else tl.Text = s; dl.Text = "" end
            sync()
        end
        function o:Destroy() card:Destroy() end
        return o
    end

    local function titleDesc(card, title, body, rightPad)
        local hasBody = #body > 0
        text(card, title, {
            Position = pos(14, hasBody and 7 or 0), Size = UDim2.new(1, -(rightPad or 20), 0, hasBody and 20 or 44),
            Font = Enum.Font.GothamBold, TextSize = 13,
        })
        if hasBody then
            text(card, body, {
                Position = pos(14, 26), Size = UDim2.new(1, -(rightPad or 20), 0, 16),
                TextColor3 = muted, TextSize = 10.5,
            })
        end
    end

    function obj:AddButton(titleOrOpts, desc, callback)
        local title, body, cb = titleOrOpts, desc, callback
        if type(titleOrOpts) == "table" then title = titleOrOpts.Title or titleOrOpts.Text; body = titleOrOpts.Desc; cb = titleOrOpts.Callback end
        title = tostring(title or "Button"); body = tostring(body or "")
        local h = #body > 0 and 50 or 42
        local btn = new("TextButton", {
            Size = UDim2.new(1, 0, 0, h), Text = "", AutoButtonColor = false,
            BackgroundColor3 = C(99, 123, 155), BackgroundTransparency = .72, BorderSizePixel = 0,
        }, scroll)
        round(btn, 12)
        stroke(btn, C(198, 221, 255), .8, 1)
        local sp = pressable(btn, .97)
        local tl = text(btn, title, {
            Position = pos(14, #body > 0 and 7 or 0), Size = UDim2.new(1, -56, 0, #body > 0 and 20 or h),
            Font = Enum.Font.GothamBold, TextSize = 13,
        })
        if #body > 0 then
            text(btn, body, { Position = pos(14, 27), Size = UDim2.new(1, -56, 0, 16), TextColor3 = muted, TextSize = 10.5 })
        end
        local ic = icon(btn, "arrow", 0, 0, 16, accent)
        if ic then
            ic.AnchorPoint = Vector2.new(1, .5)
            ic.Position = UDim2.new(1, -14, .5, 0)
            useAccent(ic, "ImageColor3")
        end
        cardConn(btn, btn.Activated, function() sp.t = 1; if cb then cb() end end)
        local o = { Frame = btn }
        function o:SetText(t) tl.Text = tostring(t or "") end
        function o:SetCallback(fn) cb = fn end
        function o:SetActive(active) btn.BackgroundTransparency = active and .45 or .72 end
        function o:Destroy() btn:Destroy() end
        return o
    end

    function obj:AddDualButtons(optsOrLeft, rightOpt)
        local left, right = optsOrLeft, rightOpt
        if type(optsOrLeft) == "table" and (optsOrLeft.Left or optsOrLeft.Right) then
            left, right = optsOrLeft.Left, optsOrLeft.Right
        end
        left = left or {}; right = right or {}
        local row = new("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1 }, scroll)
        local function half(spec, xs, xo)
            local b = new("TextButton", {
                Position = UDim2.new(xs, xo, 0, 0), Size = UDim2.new(.5, -4, 1, 0), Text = "", AutoButtonColor = false,
                BackgroundColor3 = C(99, 123, 155), BackgroundTransparency = .72, BorderSizePixel = 0,
            }, row)
            round(b, 12)
            stroke(b, C(198, 221, 255), .8, 1)
            local sp = pressable(b, .96)
            local hasDesc = spec.Desc and #tostring(spec.Desc) > 0
            text(b, tostring(spec.Text or spec.Title or ""), {
                Position = pos(12, hasDesc and 6 or 0), Size = UDim2.new(1, -24, 0, hasDesc and 20 or 50),
                Font = Enum.Font.GothamBold, TextSize = 12.5,
            })
            if hasDesc then
                text(b, tostring(spec.Desc), { Position = pos(12, 27), Size = UDim2.new(1, -24, 0, 16), TextColor3 = muted, TextSize = 10 })
            end
            cardConn(b, b.Activated, function() sp.t = 1; if spec.Callback then spec.Callback() end end)
            return b
        end
        half(left, 0, 0)
        half(right, .5, 4)
        return { Frame = row, Destroy = function() row:Destroy() end }
    end

    function obj:AddToggle(titleOrOpts, desc, defaultVal, callback)
        local title, body, def, cb = titleOrOpts, desc, defaultVal, callback
        if type(titleOrOpts) == "table" then
            title = titleOrOpts.Title; body = titleOrOpts.Desc; def = titleOrOpts.Default; cb = titleOrOpts.Callback
        end
        title = tostring(title or "Toggle"); body = tostring(body or "")
        local card = baseCard(scroll, #body > 0 and 54 or 44)
        titleDesc(card, title, body, 90)
        local track = new("TextButton", {
            AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -12, .5, 0), Size = pos(52, 28),
            Text = "", AutoButtonColor = false, BackgroundColor3 = C(70, 84, 104), BorderSizePixel = 0,
        }, card)
        round(track, 14)
        local knob = new("Frame", { Position = pos(3, 3), Size = pos(22, 22), BackgroundColor3 = white, BorderSizePixel = 0 }, track)
        round(knob, 11)
        local state = def == true
        local sp, press = spring(state and 1 or 0, .72, 25), spring(0, .75, 28)
        local input
        cardConn(track, track.InputBegan, function(i)
            if not input and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
                input = i; press.t = 1
            end
        end)
        cardConn(track, UIS.InputEnded, function(i) if i == input then input = nil; press.t = 0 end end)
        local o = { Frame = card, Value = state }
        local function apply(v, silent)
            state = v == true
            o.Value = state
            sp.t = state and 1 or 0
            if not silent and cb then cb(state) end
        end
        cardConn(track, track.Activated, function() apply(not state, false) end)
        table.insert(S.anims, { inst = card, update = function(dt)
            local t = math.clamp(step(sp, dt), 0, 1)
            local p = math.clamp(step(press, dt), 0, 1)
            local w = 22 + 8 * p
            knob.Size = pos(w, 22)
            knob.Position = pos(3 + (46 - w) * t, 3)
            track.BackgroundColor3 = C(70, 84, 104):Lerp(C(57, 190, 139), t)
        end })
        track.BackgroundColor3 = state and C(57, 190, 139) or C(70, 84, 104)
        function o:Set(v, silent) apply(v, silent) end
        o.SetValue = o.Set
        function o:Get() return state end
        function o:Destroy() card:Destroy() end
        return o
    end

    function obj:AddSlider(titleOrOpts, desc, minVal, maxVal, defaultVal, stepVal, callback)
        local title, body, minV, maxV, defV, stp, cb = titleOrOpts, desc, minVal, maxVal, defaultVal, stepVal, callback
        if type(titleOrOpts) == "table" then
            title = titleOrOpts.Title; body = titleOrOpts.Desc; minV = titleOrOpts.Min; maxV = titleOrOpts.Max
            defV = titleOrOpts.Default; stp = titleOrOpts.Step; cb = titleOrOpts.Callback
        end
        title = tostring(title or "Slider"); body = tostring(body or "")
        minV = tonumber(minV) or 0; maxV = tonumber(maxV) or 100; stp = tonumber(stp) or 1
        local cur = math.clamp(tonumber(defV) or minV, minV, maxV)
        local hasBody = #body > 0
        local card = baseCard(scroll, hasBody and 74 or 62)
        text(card, title, { Position = pos(14, 7), Size = UDim2.new(1, -90, 0, 20), Font = Enum.Font.GothamBold, TextSize = 13 })
        local valLbl = text(card, "", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 7), Size = pos(70, 20),
            TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.GothamBold, TextSize = 12,
        })
        useAccent(valLbl, "TextColor3")
        if hasBody then
            text(card, body, { Position = pos(14, 26), Size = UDim2.new(1, -28, 0, 16), TextColor3 = muted, TextSize = 10.5 })
        end
        local ty = hasBody and 52 or 42
        local bar = new("Frame", {
            Position = pos(14, ty), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = white,
            BackgroundTransparency = .85, BorderSizePixel = 0,
        }, card)
        round(bar, 3)
        local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0 }, bar)
        round(fill, 3)
        useAccent(fill, "BackgroundColor3")
        local knob = new("Frame", {
            AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(0, 0, .5, 0), Size = pos(16, 16),
            BackgroundColor3 = white, BorderSizePixel = 0,
        }, bar)
        round(knob, 8)
        local hit = new("TextButton", {
            Position = pos(8, ty - 10), Size = UDim2.new(1, -16, 0, 26), BackgroundTransparency = 1, Text = "",
        }, card)

        local function snap(v)
            local s = minV + math.floor(((v - minV) / stp) + .5) * stp
            s = math.clamp(s, minV, maxV)
            if stp < 1 then
                local mult = 10 ^ (stp < .1 and 2 or 1)
                s = math.floor(s * mult + .5) / mult
            end
            return s
        end
        local function fmt(v)
            if stp < 1 then
                return (string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", ""))
            end
            return tostring(math.floor(v + .5))
        end
        local o = { Frame = card, Value = cur }
        local function render()
            local t = maxV > minV and (cur - minV) / (maxV - minV) or 0
            fill.Size = UDim2.new(t, 0, 1, 0)
            knob.Position = UDim2.new(t, 0, .5, 0)
            valLbl.Text = fmt(cur)
        end
        render()
        local function setFromX(px, silent)
            local w = math.max(bar.AbsoluteSize.X, 1)
            local t = math.clamp((px - bar.AbsolutePosition.X) / w, 0, 1)
            local v = snap(minV + (maxV - minV) * t)
            if v ~= cur then
                cur = v; o.Value = v
                render()
                if not silent and cb then cb(v) end
            end
        end
        local dragging
        cardConn(hit, hit.InputBegan, function(i)
            if not dragging and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
                dragging = i
                scroll.ScrollingEnabled = false
                setFromX(i.Position.X)
            end
        end)
        cardConn(hit, UIS.InputChanged, function(i)
            if dragging and (i == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
                setFromX(i.Position.X)
            end
        end)
        cardConn(hit, UIS.InputEnded, function(i)
            if i == dragging then dragging = nil; scroll.ScrollingEnabled = true end
        end)
        function o:Set(v, silent)
            cur = snap(math.clamp(tonumber(v) or cur, minV, maxV))
            o.Value = cur
            render()
            if not silent and cb then cb(cur) end
        end
        o.SetValue = o.Set
        function o:Destroy() card:Destroy() end
        return o
    end

    function obj:AddDropdown(titleOrOpts, desc, values, defaultVal, callback)
        local title, body, vals, def, cb = titleOrOpts, desc, values, defaultVal, callback
        if type(titleOrOpts) == "table" then
            title = titleOrOpts.Title; body = titleOrOpts.Desc; vals = titleOrOpts.Values or titleOrOpts.Options
            def = titleOrOpts.Default; cb = titleOrOpts.Callback
        end
        title = tostring(title or "Dropdown"); body = tostring(body or "")
        local list = {}
        for _, v in ipairs(vals or {}) do table.insert(list, v) end
        local selected = def
        local card = baseCard(scroll, nil)
        new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
        local header = new("Frame", {
            Size = UDim2.new(1, 0, 0, #body > 0 and 54 or 44), BackgroundTransparency = 1, LayoutOrder = 1,
        }, card)
        titleDesc(header, title, body, 150)
        local valBtn = new("TextButton", {
            AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -12, .5, 0), Size = pos(128, 28),
            Text = "", AutoButtonColor = false, BackgroundColor3 = C(99, 123, 155), BackgroundTransparency = .6, BorderSizePixel = 0,
        }, header)
        round(valBtn, 9)
        local valLbl = text(valBtn, "", {
            Position = pos(10, 0), Size = UDim2.new(1, -26, 1, 0), TextSize = 11.5, Font = Enum.Font.GothamBold,
        })
        local chev = text(valBtn, "▾", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = pos(12, 28),
            TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = muted, TextSize = 12,
        })
        local wrap = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, Visible = false, LayoutOrder = 2 }, card)
        local lst = new("ScrollingFrame", {
            Position = pos(10, 0), Size = UDim2.new(1, -20, 1, -8), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
        }, wrap)
        new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, lst)

        local o = { Frame = card, Value = selected, Values = list }
        local isOpen = false
        local function showValue()
            valLbl.Text = selected ~= nil and tostring(selected) or "Chọn..."
            o.Value = selected
        end
        local function close() isOpen = false; wrap.Visible = false; chev.Text = "▾" end
        local function rebuild()
            for _, ch in ipairs(lst:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
            for idx, v in ipairs(list) do
                local ob = new("TextButton", {
                    Size = UDim2.new(1, -4, 0, 28), Text = "", AutoButtonColor = false, LayoutOrder = idx,
                    BackgroundColor3 = accent, BackgroundTransparency = (v == selected) and .72 or 1, BorderSizePixel = 0,
                }, lst)
                round(ob, 8)
                text(ob, tostring(v), { Position = pos(10, 0), Size = UDim2.new(1, -20, 1, 0), TextSize = 11.5 })
                ob.Activated:Connect(function()
                    o:Set(v, false)
                    close()
                end)
            end
            wrap.Size = UDim2.new(1, 0, 0, math.min(#list * 31 + 4, 184) + 8)
        end
        function o:Set(v, silent)
            selected = v
            showValue()
            if not silent and cb then cb(v) end
        end
        o.SetValue = o.Set
        function o:Refresh(newOpts, keepCurrent)
            list = {}
            for _, v in ipairs(newOpts or {}) do table.insert(list, v) end
            o.Values = list
            if not keepCurrent then
                local found = false
                for _, v in ipairs(list) do if v == selected then found = true; break end end
                if not found then selected = list[1] end
            end
            showValue()
            if isOpen then close() end
        end
        function o:Destroy() card:Destroy() end
        showValue()
        cardConn(valBtn, valBtn.Activated, function()
            if isOpen then close() else
                rebuild()
                isOpen = true; wrap.Visible = true; chev.Text = "▴"
            end
        end)
        return o
    end

    function obj:AddInput(titleOrOpts, desc, placeholder, defaultVal, callback)
        local title, body, ph, def, cb = titleOrOpts, desc, placeholder, defaultVal, callback
        if type(titleOrOpts) == "table" then
            title = titleOrOpts.Title; body = titleOrOpts.Desc; ph = titleOrOpts.Placeholder
            def = titleOrOpts.Default; cb = titleOrOpts.Callback
        end
        title = tostring(title or "Input"); body = tostring(body or "")
        local card = baseCard(scroll, #body > 0 and 54 or 44)
        titleDesc(card, title, body, 200)
        local boxWrap = new("Frame", {
            AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -12, .5, 0), Size = pos(170, 28),
            BackgroundColor3 = C(14, 18, 28), BackgroundTransparency = .35, BorderSizePixel = 0,
        }, card)
        round(boxWrap, 9)
        stroke(boxWrap, C(198, 221, 255), .8, 1)
        local box = new("TextBox", {
            Position = pos(8, 0), Size = UDim2.new(1, -16, 1, 0), BackgroundTransparency = 1,
            Text = tostring(def or ""), PlaceholderText = tostring(ph or ""), PlaceholderColor3 = C(110, 124, 148),
            TextColor3 = white, TextSize = 11.5, Font = Enum.Font.Gotham, ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, boxWrap)
        local o = { Frame = card, Value = box.Text }
        cardConn(box, box.FocusLost, function()
            o.Value = box.Text
            if cb then cb(box.Text) end
        end)
        function o:Set(v, silent)
            box.Text = tostring(v or "")
            o.Value = box.Text
            if not silent and cb then cb(box.Text) end
        end
        o.SetValue = o.Set
        function o:Destroy() card:Destroy() end
        return o
    end

    function obj:AddKeybind(titleOrOpts, desc, defaultKey, callback)
        local title, body, defKey, cb = titleOrOpts, desc, defaultKey, callback
        if type(titleOrOpts) == "table" then
            title = titleOrOpts.Title; body = titleOrOpts.Desc; defKey = titleOrOpts.Default; cb = titleOrOpts.Callback
        end
        title = tostring(title or "Keybind"); body = tostring(body or "")
        local curName = tostring(defKey or "Insert")
        local curCode = resolveKeyCode(curName)
        local listening = false
        local card = baseCard(scroll, #body > 0 and 54 or 44)
        titleDesc(card, title, body, 130)
        local keyBtn = new("TextButton", {
            AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -12, .5, 0), Size = pos(96, 28),
            Text = curName == "None" and "Trống" or curName, AutoButtonColor = false,
            BackgroundColor3 = C(14, 18, 28), BackgroundTransparency = .35, BorderSizePixel = 0,
            TextColor3 = accent, TextSize = 11.5, Font = Enum.Font.GothamBold,
        }, card)
        round(keyBtn, 9)
        local ks = stroke(keyBtn, C(198, 221, 255), .8, 1)
        useAccent(keyBtn, "TextColor3")
        local o = { Frame = card, Value = curName }
        local changeListeners, clickListeners = {}, {}
        function o:Set(k)
            curName = tostring(k or "None")
            curCode = resolveKeyCode(curName)
            o.Value = curName
            keyBtn.Text = curName == "None" and "Trống" or curName
            for _, fn in ipairs(changeListeners) do fn(curName) end
        end
        o.SetValue = o.Set
        function o:OnChanged(fn) if type(fn) == "function" then table.insert(changeListeners, fn) end end
        function o:OnClick(fn) if type(fn) == "function" then table.insert(clickListeners, fn) end end
        function o:Destroy() card:Destroy() end
        cardConn(keyBtn, keyBtn.Activated, function()
            listening = true
            keyBtn.Text = "Nhấn phím..."
            ks.Color = accent; ks.Transparency = .3
        end)
        cardConn(card, UIS.InputBegan, function(input, processed)
            if listening then
                if input.UserInputType == Enum.UserInputType.Keyboard then
                    listening = false
                    ks.Color = C(198, 221, 255); ks.Transparency = .8
                    if input.KeyCode == Enum.KeyCode.Escape then o:Set("None") else o:Set(input.KeyCode.Name) end
                end
                return
            end
            if processed or UIS:GetFocusedTextBox() then return end
            if curCode and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == curCode then
                if cb then cb(curName) end
                for _, fn in ipairs(clickListeners) do fn(curName) end
            end
        end)
        return o
    end
end

-- ============================================================================
-- Notify / Theme / Destroy cấp thư viện
-- ============================================================================
function Lib.Notify(a, b, c, d)
    ensureGui()
    if a == Lib then
        if type(b) == "table" then return notifyImpl(b.Title, b.Content or b.Desc, b.Duration) end
        return notifyImpl(b, c, d)
    end
    if type(a) == "table" then return notifyImpl(a.Title, a.Content or a.Desc, a.Duration) end
    return notifyImpl(a, b, c)
end

function Lib:SetTheme(_palette)
    -- Giữ nguyên bảng màu Liquid Glass (đổi tông qua Window:ApplyDynamicPalette)
end

function Lib:Toggle()
    for _, w in ipairs(Lib.Windows) do w:Toggle() end
end

function Lib:Destroy()
    for i = #Lib.Windows, 1, -1 do pcall(function() Lib.Windows[i]:Destroy() end) end
    if S.gui then pcall(function() S.gui:Destroy() end) end
end
Lib.Unload = Lib.Destroy

-- ============================================================================
-- Cửa sổ
-- ============================================================================
function Lib:CreateWindow(optsOrTitle)
    local opts = type(optsOrTitle) == "table" and optsOrTitle or { Title = tostring(optsOrTitle or "") }
    ensureGui()
    local W = math.clamp(opts.Size and opts.Size.X.Offset or 700, 560, 720)
    local H = math.clamp(opts.Size and opts.Size.Y.Offset or 440, 380, 440)
    local isMobile = opts.Platform == "Mobile"
    local NAVW, PX = 150, 14
    local PANEX = PX + NAVW + 12
    local PW, PH = W - PANEX - PX, H - 78

    local Window = {
        Title = tostring(opts.Title or "Window"), Tabs = {}, Visible = true, Destroyed = false,
        ScreenGui = S.gui, _footer = {},
    }

    local holder = new("Frame", {
        AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .55), Size = pos(W, H), BackgroundTransparency = 1,
    }, S.root)
    local fit = new("UIScale", { Scale = 1 }, holder)
    local motion = new("Frame", {
        AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
    }, holder)
    local zoom = new("UIScale", { Scale = .8 }, motion)
    local openSpring = spring(.8, .76, 19)
    openSpring.t = 1

    local win = glass(motion, 0, 0, W, H, 24, .25, true)
    win.ZIndex = 2
    local bg = new("ImageLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "", ImageTransparency = .55,
        ScaleType = Enum.ScaleType.Crop, ZIndex = 1, Visible = false,
    }, win)
    round(bg, 24)

    text(win, string.upper(Window.Title), { Position = pos(24, 10), Size = pos(240, 28), TextSize = 16, Font = Enum.Font.GothamBold })
    text(win, string.upper(tostring(opts.Subtitle or "")), { Position = pos(24, 37), Size = pos(240, 16), TextSize = 10, TextColor3 = muted })
    local pill = new("Frame", {
        Position = pos(W > 640 and 270 or 230, 14), Size = pos(78, 25), BackgroundColor3 = C(91, 190, 165),
        BackgroundTransparency = .81, BorderSizePixel = 0,
    }, win)
    round(pill, 13)
    new("Frame", { Position = pos(9, 9), Size = pos(7, 7), BackgroundColor3 = C(113, 242, 178), BorderSizePixel = 0 }, pill)
    round(pill:FindFirstChildOfClass("Frame"), 4)
    text(pill, "ONLINE", { Position = pos(22, 0), Size = pos(54, 25), TextSize = 10, Font = Enum.Font.GothamBold })

    local reopen = button(S.root, opts.Title and "Menu" or "Menu", "sparkles", 0, 0, 120, 42, function() Window:SetVisible(true) end, true)
    reopen.AnchorPoint = Vector2.new(.5, 1)
    reopen.Position = UDim2.new(.5, 0, 1, -15)
    reopen.Visible = false

    local closeArmed = 0
    local bx = W - PX - 38
    button(win, "", "close", bx, 13, 38, 34, function()
        if os.clock() - closeArmed < 3 then
            if opts.OnUnload then opts.OnUnload() else Window:Destroy() end
        else
            closeArmed = os.clock()
            Lib.Notify(Lib, "Tắt script?", "Bấm X lần nữa trong 3 giây để tắt hẳn.", 2.4)
        end
    end)
    button(win, "", "minus", bx - 42, 13, 38, 34, function() Window:SetVisible(false) end)
    local nextX = bx - 84
    button(win, "", "settings", nextX, 13, 38, 34, function() if opts.OnSettings then opts.OnSettings() end end)
    if isMobile then
        button(win, "", "play", nextX - 42, 13, 38, 34, function() if opts.OnMobileCombo then opts.OnMobileCombo() end end, true)
    end

    -- Nav
    local nav = glass(win, PX, 64, NAVW, PH, 18, .60, false)
    nav.ZIndex = 3
    local tabScroll = new("ScrollingFrame", {
        Position = pos(4, 6), Size = UDim2.new(1, -8, 1, -88), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
    }, nav)
    new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, tabScroll)
    local prof = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 78), BackgroundTransparency = 1 }, nav)
    new("Frame", { Size = UDim2.new(1, -20, 0, 1), Position = pos(10, 0), BackgroundColor3 = white, BackgroundTransparency = .88, BorderSizePixel = 0 }, prof)
    local avatar = new("ImageLabel", { Position = pos(10, 10), Size = pos(34, 34), BackgroundColor3 = C(60, 75, 100), BackgroundTransparency = .4, Image = "" }, prof)
    round(avatar, 17)
    local nameLbl = text(prof, tostring(Players.LocalPlayer and Players.LocalPlayer.DisplayName or "Player"), {
        Position = pos(50, 10), Size = UDim2.new(1, -56, 0, 16), TextSize = 12, Font = Enum.Font.GothamBold,
    })
    local bountyLbl = text(prof, "", { Position = pos(50, 27), Size = UDim2.new(1, -56, 0, 14), TextSize = 10, TextColor3 = muted })
    local footLbl = text(prof, "", { Position = pos(10, 52), Size = UDim2.new(1, -16, 0, 14), TextSize = 9.5, TextColor3 = muted })

    local pane = new("Frame", { Position = pos(PANEX, 64), Size = pos(PW, PH), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 }, win)

    -- Tab system
    local active, oldPage, direction = nil, nil, 1
    local pageSpring = spring(0, .82, 25)

    local function setTabActive(tab, on)
        tab._btn.BackgroundTransparency = on and .7 or 1
        tab._label.TextColor3 = on and white or muted
    end

    function Window:SelectTab(target)
        local tab = target
        if type(target) == "number" then tab = self.Tabs[target] end
        if type(target) == "string" then
            for _, t in ipairs(self.Tabs) do if t.Title == target then tab = t end end
        end
        if not tab or tab == active then return end
        local ai, ti = 0, 0
        for i, t in ipairs(self.Tabs) do
            if t == active then ai = i end
            if t == tab then ti = i end
        end
        if oldPage then oldPage.Visible = false; oldPage.Position = pos(0, 0) end
        if active then
            setTabActive(active, false)
            oldPage = active._scroll
            direction = ti > ai and 1 or -1
            pageSpring.x = 0; pageSpring.v = 0; pageSpring.t = 1
            tab._scroll.Position = pos(direction * PW, 0)
        end
        tab._scroll.Visible = true
        setTabActive(tab, true)
        active = tab
    end

    function Window:AddTab(nameOrOpts, iconKey, subtitle)
        local title = type(nameOrOpts) == "table" and (nameOrOpts.Title or "Tab") or tostring(nameOrOpts or "Tab")
        local ic = type(nameOrOpts) == "table" and nameOrOpts.Icon or iconKey or "•"
        local sub = type(nameOrOpts) == "table" and nameOrOpts.Subtitle or subtitle

        local btn = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 36), Text = "", AutoButtonColor = false, BackgroundColor3 = accent,
            BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = #self.Tabs + 1,
        }, tabScroll)
        round(btn, 10)
        useAccent(btn, "BackgroundColor3")
        local sp = pressable(btn, .95)
        local iconTxt = tostring(ic)
        if icons[iconTxt] then
            icon(btn, iconTxt, 9, 10, 16, white)
        else
            local glyph = (#iconTxt <= 4) and iconTxt or "•"
            text(btn, glyph, { Position = pos(6, 0), Size = pos(24, 36), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14 })
        end
        local lbl = text(btn, title, {
            Position = pos(34, 0), Size = UDim2.new(1, -38, 1, 0), TextSize = 12, Font = Enum.Font.GothamBold, TextColor3 = muted,
        })

        local scroll = new("ScrollingFrame", {
            Name = "Page_" .. title, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = isMobile and 4 or 3, ScrollBarImageColor3 = accent, CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
        }, pane)
        useAccent(scroll, "ScrollBarImageColor3")
        new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, scroll)
        new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 12) }, scroll)

        local head = new("Frame", { Size = UDim2.new(1, 0, 0, sub and 46 or 32), BackgroundTransparency = 1 }, scroll)
        text(head, title, { Position = pos(2, 0), Size = UDim2.new(1, 0, 0, 28), TextSize = 21, Font = Enum.Font.GothamBold })
        if sub then
            text(head, tostring(sub), { Position = pos(2, 27), Size = UDim2.new(1, 0, 0, 16), TextSize = 11, TextColor3 = muted })
        end

        local Tab = { Title = title, _btn = btn, _label = lbl, _scroll = scroll }
        attach(Tab, scroll)
        function Tab:AddSubTab() return Tab end

        table.insert(self.Tabs, Tab)
        cardConn(btn, btn.Activated, function() sp.t = 1; Window:SelectTab(Tab) end)
        if not active then Window:SelectTab(Tab) end
        return Tab
    end

    -- Hồ sơ / footer
    function Window:SetProfile(info)
        if type(info) ~= "table" then return end
        if info.Name then nameLbl.Text = tostring(info.Name) end
        if info.Bounty ~= nil then bountyLbl.Text = "Truy nã: " .. tostring(info.Bounty) end
        if info.UserId then avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(info.UserId) .. "&w=100&h=100" end
    end
    local fps, fpsAcc, fpsN = 60, 0, 0
    local function renderFooter()
        local ex = Window._footer.Executor
        footLbl.Text = (ex and tostring(ex) or "") .. ((ex and " • ") or "") .. tostring(fps) .. " fps"
    end
    function Window:SetFooterInfo(info)
        if type(info) ~= "table" then return end
        for k, v in pairs(info) do Window._footer[k] = v end
        renderFooter()
    end

    -- Nền / màu
    function Window:SetBackgroundOpacity(a)
        bg.ImageTransparency = math.clamp(tonumber(a) or .45, 0, 1)
    end
    function Window:SetBackgroundImage(raw, opacity, _auto)
        raw = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "" then bg.Visible = false; bg.Image = ""; return true, "Cleared" end
        if opacity then Window:SetBackgroundOpacity(opacity) end
        if raw:match("^%d+$") then raw = "rbxassetid://" .. raw end
        if raw:match("^rbxassetid://") or raw:match("^rbxthumb://") then
            bg.Image = raw; bg.Visible = true
            return true, "OK"
        end
        if raw:match("^https?://") then
            if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
                return false, "Trình chạy không hỗ trợ tải ảnh từ link (cần writefile + getcustomasset)."
            end
            local ok, data = pcall(function() return game:HttpGet(raw) end)
            if not ok or type(data) ~= "string" or #data < 16 then return false, "Không tải được ảnh từ link." end
            local path = "ZenHub/ui_bg_cache.png"
            local okW = pcall(function()
                if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("ZenHub") then makefolder("ZenHub") end
                writefile(path, data)
            end)
            if not okW then return false, "Không ghi được file ảnh nền." end
            local okA, asset = pcall(getcustomasset, path)
            if not okA or not asset then return false, "Không nạp được ảnh nền." end
            bg.Image = asset; bg.Visible = true
            return true, "OK"
        end
        return false, "Link/ID ảnh không hợp lệ."
    end
    function Window:ApplyDynamicPalette(col)
        setAccent(typeof(col) == "Color3" and col or nil)
    end

    -- Hiện / ẩn
    function Window:SetVisible(v)
        v = v == true
        if Window.Visible == v then return end
        Window.Visible = v
        openSpring.t = v and 1 or .78
        if v then holder.Visible = true; reopen.Visible = false end
    end
    function Window:Toggle() Window:SetVisible(not Window.Visible) end
    function Window:Notify(...) Lib.Notify(Lib, ...) end
    function Window:Destroy()
        if Window.Destroyed then return end
        Window.Destroyed = true
        for i, w in ipairs(Lib.Windows) do if w == Window then table.remove(Lib.Windows, i); break end end
        pcall(function() holder:Destroy() end)
        pcall(function() reopen:Destroy() end)
    end

    -- Phím tắt ẩn/hiện
    local toggleKeys = opts.ToggleKeys or {}
    local tkConn = onc(UIS.InputBegan, function(i, processed)
        if Window.Destroyed or processed or UIS:GetFocusedTextBox() then return end
        for _, k in ipairs(toggleKeys) do
            if i.KeyCode == k then Window:Toggle(); return end
        end
    end)
    holder.Destroying:Connect(function() pcall(function() tkConn:Disconnect() end) end)

    -- Kéo cửa sổ (chỉ thanh tiêu đề)
    local offset = Vector2.zero
    local drag = new("TextButton", {
        Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Position = pos(13, 5), Size = pos(W > 640 and 340 or 300, 49), ZIndex = 4,
    }, win)
    local pointer, origin, base
    cardConn(drag, drag.InputBegan, function(i)
        if not pointer and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            pointer = i; origin = Vector2.new(i.Position.X, i.Position.Y); base = offset
        end
    end)
    cardConn(drag, UIS.InputChanged, function(i)
        if pointer and (i == pointer or (pointer.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
            offset = base + Vector2.new(i.Position.X, i.Position.Y) - origin
        end
    end)
    cardConn(drag, UIS.InputEnded, function(i) if i == pointer then pointer = nil end end)

    -- Cập nhật mỗi frame
    table.insert(S.updaters, function(dt, d, vp)
        if Window.Destroyed then return true end
        fpsAcc += dt; fpsN += 1
        if fpsAcc >= 1 then fps = math.floor(fpsN / fpsAcc + .5); fpsAcc = 0; fpsN = 0; renderFooter() end
        fit.Scale = math.max(.1, math.min(1, (vp.X - 24) / W, (vp.Y - 32) / (H + 20)))
        local sx, sy = W * fit.Scale / 2, H * fit.Scale / 2
        local cy = vp.Y * .55
        local mx = math.max(0, vp.X / 2 - sx - 4)
        offset = Vector2.new(
            math.clamp(offset.X, -mx, mx),
            math.clamp(offset.Y, math.min(0, sy + 4 - cy), math.max(0, vp.Y - sy - 4 - cy))
        )
        holder.Position = UDim2.new(.5, offset.X, .55, offset.Y)
        zoom.Scale = step(openSpring, d)
        if not Window.Visible and openSpring.x == openSpring.t then holder.Visible = false; reopen.Visible = true end
        if oldPage and active then
            local t = math.clamp(step(pageSpring, d), 0, 1)
            active._scroll.Position = pos(direction * PW * (1 - t), 0)
            oldPage.Position = pos(-direction * PW * t, 0)
            if pageSpring.x == 1 then oldPage.Visible = false; oldPage.Position = pos(0, 0); oldPage = nil; active._scroll.Position = pos(0, 0) end
        end
        return false
    end)

    table.insert(Lib.Windows, Window)
    task.defer(function()
        if not Window.Destroyed then Lib.Notify(Lib, "ZEN HUB", "Liquid Glass sẵn sàng", 2) end
    end)
    return Window
end

return Lib
end)

-- ======================================================================
-- UI API (đây là phần file chức năng gọi vào)
-- ======================================================================
local Theme = __require("Theme")
local Components = __require("Components")
local ZenUI = __require("LiquidGlass")

local UI = {
    Theme = Theme,
    Components = Components,
    Library = ZenUI,
    Window = nil,
    SettingsTab = nil,
    ActiveLoading = nil,
}

function UI.ApplyTheme(Core)
    Theme.ApplyZenTheme(ZenUI, Core)
end

function UI.Notify(Core, title, text, duration)
    return Components.Notify(ZenUI, Core, title, text, duration or 3)
end

-- Hủy intro đang chạy (gọi khi dọn dẹp)
function UI.Destroy()
    if UI.ActiveLoading and type(UI.ActiveLoading.Destroy) == "function" then
        pcall(function() UI.ActiveLoading:Destroy() end)
    end
    UI.ActiveLoading = nil
end

-- Liquid Glass không cần intro nặng (đã có Dynamic Island chào khi mở)
function UI.PlayIntro(_Core, _platform)
end

-- Tạo cửa sổ Liquid Glass + telemetry. hooks = { OnUnload = fn, BeforeSnap = snapshot }
function UI.CreateWindow(ctx, platform, hooks)
    hooks = hooks or {}
    local Core = ctx.Core
    local Library = ZenUI
    local selectedPlatform = platform
    local Players = game:GetService("Players")
    local LocalPlayer = Players.LocalPlayer

    local Window
    Window = Library:CreateWindow({
        Title = "ZEN AUTO COMBO",
        Subtitle = "Blox Fruits",
        Size = UDim2.fromOffset(800, 500),
        Platform = selectedPlatform,
        ToggleKeys = {
            Enum.KeyCode.LeftControl,
            Enum.KeyCode.RightControl,
            Enum.KeyCode.RightShift,
        },
        OnUnload = function()
            if type(hooks.OnUnload) == "function" then
                hooks.OnUnload()
            end
        end,
        OnSettings = function()
            if UI.SettingsTab and Window and type(Window.SelectTab) == "function" then
                Window:SelectTab(UI.SettingsTab)
            end
        end,
        OnMobileCombo = function()
            local genv = type(getgenv) == "function" and getgenv() or nil
            if genv and type(genv.__ZEN_TRIGGER_COMBO) == "function" then
                Core.SafeCall("MobileCombo", genv.__ZEN_TRIGGER_COMBO)
            else
                Components.Notify(Library, Core, "ZEN AUTO COMBO", "Nhấn phím kích hoạt (mặc định F6) trong tab Macro Combo để bật/tắt combo!", 3)
            end
        end,
    })

    UI.Window = Window
    Core.State.Window = Window
    ctx.Window = Window
    Theme.ApplyZenTheme(Library, Core)

    if Window.ScreenGui then
        Core.TrackInstance(Window.ScreenGui)
    end
    if hooks.BeforeSnap then
        Core.CaptureNewGuiInstances(hooks.BeforeSnap)
    end

    -- Live Telemetry helpers (Player, Bounty, Executor; Ping/FPS/Server/SessionTime handled by ZenUI)

    local function detectExecutorName()
        if type(identifyexecutor) == "function" then
            local ok, name = pcall(identifyexecutor)
            if ok and name and #tostring(name) > 0 then
                return tostring(name)
            end
        end
        if type(getexecutorname) == "function" then
            local ok, name = pcall(getexecutorname)
            if ok and name and #tostring(name) > 0 then
                return tostring(name)
            end
        end
        return "Trình chạy"
    end

    local function formatBountyNumber(val)
        local num = tonumber(val)
        if not num then
            return tostring(val or "0")
        end
        if num >= 1000000 then
            return string.format("%.2fM", num / 1000000)
        elseif num >= 1000 then
            return string.format("%.1fK", num / 1000)
        end
        return tostring(math.floor(num))
    end

    local function readPlayerBounty()
        if not LocalPlayer then
            return "0"
        end
        local ok, res = pcall(function()
            local ls = LocalPlayer:FindFirstChild("leaderstats")
            if ls then
                local stat = ls:FindFirstChild("Bounty/Honor") or ls:FindFirstChild("Bounty") or ls:FindFirstChild("Honor")
                if stat then
                    return formatBountyNumber(stat.Value)
                end
            end
            return "0"
        end)
        return ok and res or "0"
    end

    local function syncTelemetry()
        if Core.State.Disposed or Window.Destroyed then
            return
        end
        if type(Window.SetProfile) == "function" and LocalPlayer then
            Window:SetProfile({
                Name = LocalPlayer.DisplayName or LocalPlayer.Name or "Người chơi",
                UserId = LocalPlayer.UserId,
                Bounty = readPlayerBounty(),
            })
        end
        if type(Window.SetFooterInfo) == "function" then
            Window:SetFooterInfo({
                Executor = detectExecutorName(),
            })
        end
    end

    syncTelemetry()
    Core.SpawnTask(function()
        while not Core.State.Disposed and not Window.Destroyed do
            task.wait(2)
            if Core.State.Disposed or Window.Destroyed then
                break
            end
            pcall(syncTelemetry)
        end
    end)

    return Window
end

-- Tab "Giao Diện" (phím tắt, hình nền, Discord, tắt script)
function UI.BuildSettingsTab(ctx)
    local Core = ctx.Core
    local Window = ctx.Window
    local Library = ZenUI
    local ComboShare = ctx.ComboShare
    local selectedPlatform = Core.State.Platform or "PC"

    -- UI / Settings Tab
    local uiTab = Window:AddTab("Giao Diện", "⚙", "Cài đặt phím tắt, ẩn/hiện menu & dọn dẹp script")
    Components.Section(uiTab, Core, "Điều Khiển Menu")
    Components.Label(uiTab, Core, "ZEN AUTO COMBO - Giao Diện ZenUI (" .. selectedPlatform .. ")")
    Components.Divider(uiTab, Core)
    Components.Keybind(uiTab, Core, "Phím Ẩn/Hiện Phụ", "Phím phụ để ẩn hoặc hiện menu", "Insert", function()
        if type(Window.Toggle) == "function" then
            Window:Toggle()
        end
    end)
    Components.Button(uiTab, Core, "Ẩn / Hiện Menu (Ctrl / RightShift)", "Ẩn hoặc hiện giao diện ZenUI", function()
        if type(Window.Toggle) == "function" then
            Window:Toggle()
        end
    end)

    Components.Section(uiTab, Core, "Hình Nền Menu (URL / Asset ID)")
    local BG_CFG_PATH = "ZenHub/ui_bg_cfg.json"
    local ACCENT_PRESETS = {
        ["Tự Động Theo Ảnh"] = nil,
        ["Tím Indigo"] = Color3.fromRGB(99, 102, 241),
        ["Đỏ Crimson"] = Color3.fromRGB(225, 29, 72),
        ["Hồng Rose"] = Color3.fromRGB(236, 72, 153),
        ["Xanh Cyan"] = Color3.fromRGB(14, 165, 233),
        ["Xanh Ngọc"] = Color3.fromRGB(16, 185, 129),
        ["Vàng Gold"] = Color3.fromRGB(245, 158, 11),
    }
    local bgCfg = {
        Url = "",
        Transparency = 0.45,
        AutoMatchColor = true,
        AccentPreset = "Tự Động Theo Ảnh",
    }
    local okBgRead, savedBg = Core.SafeReadJson(BG_CFG_PATH, nil)
    if okBgRead and type(savedBg) == "table" then
        if type(savedBg.Url) == "string" then
            bgCfg.Url = savedBg.Url
        end
        if tonumber(savedBg.Transparency) then
            bgCfg.Transparency = math.clamp(tonumber(savedBg.Transparency), 0.10, 0.90)
        end
        if type(savedBg.AutoMatchColor) == "boolean" then
            bgCfg.AutoMatchColor = savedBg.AutoMatchColor
        end
        if type(savedBg.AccentPreset) == "string" and ACCENT_PRESETS[savedBg.AccentPreset] ~= nil or savedBg.AccentPreset == "Tự Động Theo Ảnh" then
            bgCfg.AccentPreset = savedBg.AccentPreset
        end
    end

    local function saveBgCfg()
        Core.SafeWriteJson(BG_CFG_PATH, bgCfg)
    end

    local function applyCurrentThemeAndBg()
        local targetUrl = tostring(bgCfg.Url or "")
        local useAuto = (bgCfg.AutoMatchColor == true) and (bgCfg.AccentPreset == "Tự Động Theo Ảnh")
        if #targetUrl:gsub("%s+", "") > 0 and type(Window.SetBackgroundImage) == "function" then
            local okSet, msgSet, matchedCol = Window:SetBackgroundImage(targetUrl, bgCfg.Transparency, useAuto)
            if okSet and not useAuto and type(Window.ApplyDynamicPalette) == "function" then
                Window:ApplyDynamicPalette(ACCENT_PRESETS[bgCfg.AccentPreset])
            end
            return okSet, msgSet, matchedCol
        elseif type(Window.ApplyDynamicPalette) == "function" then
            Window:ApplyDynamicPalette(ACCENT_PRESETS[bgCfg.AccentPreset])
            return true, "Palette"
        end
        return false, "Unavailable"
    end

    local bgInput = Components.Input(uiTab, Core, "Link Ảnh Nền (URL / ID)", "Dán link ảnh https://... hoặc rbxassetid://... để xem trực tiếp", "https://... hoặc 12345678", bgCfg.Url, function(val)
        bgCfg.Url = tostring(val or "")
        saveBgCfg()
    end)

    Components.DualButtons(uiTab, Core, {
        Text = "Áp Dụng Hình Nền",
        Desc = "Tải ảnh nền và tự phối màu theo ảnh",
        Callback = function()
            local targetUrl = tostring(bgCfg.Url or "")
            if #targetUrl:gsub("%s+", "") == 0 then
                Components.Notify(Library, Core, "Hình Nền", "Vui lòng nhập link ảnh hoặc Asset ID trước!", 3)
                return
            end
            Core.SpawnTask(function()
                local okSet, msgSet, matchedCol = applyCurrentThemeAndBg()
                if okSet then
                    saveBgCfg()
                    local note = matchedCol and "Đã áp dụng ảnh nền & tự phối màu!" or "Đã cập nhật hình nền menu!"
                    Components.Notify(Library, Core, "Hình Nền", note, 3)
                else
                    Components.Notify(Library, Core, "Hình Nền", tostring(msgSet), 4)
                end
            end)
        end,
    }, {
        Text = "Xóa Hình Nền",
        Desc = "Khôi phục lại nền tối & màu mặc định",
        Callback = function()
            bgCfg.Url = ""
            saveBgCfg()
            if bgInput and type(bgInput.Set) == "function" then
                pcall(function()
                    bgInput:Set("", true)
                end)
            end
            if type(Window.SetBackgroundImage) == "function" then
                Window:SetBackgroundImage("")
            end
            Components.Notify(Library, Core, "Hình Nền", "Đã xóa hình nền & khôi phục màu mặc định!", 2)
        end,
    })

    Components.Toggle(uiTab, Core, "Tự Phối Màu Theo Ảnh Nền", "Tự động lấy màu chủ đạo của ảnh nền để phối màu cho menu", bgCfg.AutoMatchColor, function(v)
        bgCfg.AutoMatchColor = v
        saveBgCfg()
        if #bgCfg.Url:gsub("%s+", "") > 0 then
            Core.SpawnTask(applyCurrentThemeAndBg)
        end
    end)

    Components.Dropdown(uiTab, Core, "Tông Màu Chủ Đạo", "Chọn Tự Động Theo Ảnh hoặc chọn tông màu thủ công cho menu", {
        "Tự Động Theo Ảnh",
        "Tím Indigo",
        "Đỏ Crimson",
        "Hồng Rose",
        "Xanh Cyan",
        "Xanh Ngọc",
        "Vàng Gold",
    }, bgCfg.AccentPreset, function(selected)
        bgCfg.AccentPreset = tostring(selected or "Tự Động Theo Ảnh")
        saveBgCfg()
        Core.SpawnTask(applyCurrentThemeAndBg)
    end)

    Components.Slider(uiTab, Core, "Độ Mờ Hình Nền", "Chỉnh độ trong suốt của ảnh nền (0.10 = rõ, 0.90 = mờ)", 0.10, 0.90, bgCfg.Transparency, 0.05, function(v)
        bgCfg.Transparency = v
        saveBgCfg()
        if type(Window.SetBackgroundOpacity) == "function" then
            Window:SetBackgroundOpacity(v)
        end
    end)

    if #bgCfg.Url:gsub("%s+", "") > 0 or bgCfg.AccentPreset ~= "Tự Động Theo Ảnh" then
        task.delay(0.5, function()
            if not Core.State.Disposed then
                Core.SpawnTask(applyCurrentThemeAndBg)
            end
        end)
    end

    Components.Divider(uiTab, Core)
    Components.Section(uiTab, Core, "Cộng Đồng & Hỗ Trợ")
    local DISCORD_INVITE = "https://discord.gg/fuY8UmuTV"
    Components.Button(uiTab, Core, "Copy Link Discord", DISCORD_INVITE .. " — Bấm để sao chép link tham gia", function()
        local copied = false
        if ComboShare and type(ComboShare.TryCopyClipboard) == "function" then
            copied = ComboShare.TryCopyClipboard(DISCORD_INVITE)
        else
            local copyFn = (type(setclipboard) == "function" and setclipboard)
                or (type(toclipboard) == "function" and toclipboard)
                or (type(Clipboard) == "table" and type(Clipboard.set) == "function" and Clipboard.set)
            if copyFn then
                copied = pcall(copyFn, DISCORD_INVITE) == true
            end
        end
        if copied then
            Components.Notify(Library, Core, "Discord", "Đã copy link Discord: " .. DISCORD_INVITE, 3)
        else
            Components.Notify(Library, Core, "Discord", "Trình chạy không hỗ trợ copy! Link: " .. DISCORD_INVITE, 5)
        end
    end)

    Components.Divider(uiTab, Core)
    Components.Button(uiTab, Core, "Tắt Hẳn Script (Dọn Dẹp)", "Dọn dẹp toàn bộ kết nối và đóng giao diện", function()
        Core.Cleanup(false)
    end)

    UI.SettingsTab = uiTab
    return uiTab
end

-- Đăng ký để file chức năng liên kết
if type(getgenv) == "function" then
    getgenv().__ZEN_UI = UI
end

return UI
