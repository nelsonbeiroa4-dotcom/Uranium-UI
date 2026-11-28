--[[
    Uranium UI Library v2.1
    Aesthetic: Dark Bento Dashboard + Uranium Lime Glow
    Engine: Roblox Luau (Executor & Studio compatible)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- Clean up previous Uranium instance on re-execution
local GlobalEnv = (getgenv and getgenv()) or _G
if GlobalEnv.__URANIUM_ACTIVE and type(GlobalEnv.__URANIUM_ACTIVE.Unload) == "function" then
    pcall(function()
        GlobalEnv.__URANIUM_ACTIVE:Unload()
    end)
end

local Uranium = {
    Version = "2.1.0",
    Flags = {},
    Theme = {
        WindowBg       = Color3.fromRGB(13, 15, 13),
        WindowStroke   = Color3.fromRGB(34, 38, 34),
        SidebarBg      = Color3.fromRGB(22, 24, 22),
        SidebarStroke  = Color3.fromRGB(35, 39, 35),
        CardBg         = Color3.fromRGB(22, 24, 22),
        CardHover      = Color3.fromRGB(27, 30, 27),
        CardStroke     = Color3.fromRGB(37, 41, 37),
        ElementBg      = Color3.fromRGB(29, 32, 29),
        ElementHover   = Color3.fromRGB(37, 41, 37),
        ElementStroke  = Color3.fromRGB(46, 51, 46),
        InputBg        = Color3.fromRGB(17, 19, 17),
        ActiveTabBg    = Color3.fromRGB(246, 248, 246),
        ActiveTabText  = Color3.fromRGB(15, 17, 15),
        TextPrimary    = Color3.fromRGB(244, 247, 244),
        TextSecondary  = Color3.fromRGB(176, 182, 176),
        TextMuted      = Color3.fromRGB(132, 138, 132),
        Accent         = Color3.fromRGB(163, 230, 53),
        AccentGlow     = Color3.fromRGB(142, 206, 42),
        AccentDark     = Color3.fromRGB(52, 72, 22),
        Positive       = Color3.fromRGB(156, 226, 62),
        Negative       = Color3.fromRGB(239, 83, 80),
        Warning        = Color3.fromRGB(245, 184, 65),
    },
    Fonts = {
        Bold    = Font.fromEnum(Enum.Font.GothamBold),
        Medium  = Font.fromEnum(Enum.Font.GothamMedium),
        Regular = Font.fromEnum(Enum.Font.Gotham),
    }
}

-- ============================================================================
-- LUCIDE ICONS LOADER (Direct Spritesheet + Fluent Assets Fallback)
-- ============================================================================
local LucideDirect = nil
local DirectAttempted = false
local FallbackRegistry = {}
local FallbackAttempted = false

local IconAliases = {
    ["radiation"]     = { "atom", "zap", "flame" },
    ["panel-left"]    = { "sidebar", "columns", "menu" },
    ["bar-chart-2"]   = { "bar-chart", "activity" },
    ["more-vertical"] = { "more-horizontal", "ellipsis-vertical" },
    ["trash-2"]       = { "trash", "x" },
    ["refresh-cw"]    = { "rotate-cw", "refresh-ccw" },
    ["alert-triangle"]= { "triangle-alert", "alert-circle" },
    ["check-circle"]  = { "circle-check", "check" },
    ["x-circle"]      = { "circle-x", "x" },
}

local function HttpFetchLua(url)
    local ok, result = pcall(function()
        local body = game:HttpGet(url)
        local fn = loadstring(body)
        return fn and fn()
    end)
    if ok and result then
        return result
    end
    return nil
end

local function EnsureLucideDirect()
    if DirectAttempted then return end
    DirectAttempted = true

    local urls = {
        "https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/main/source.lua",
        "https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/refs/heads/main/source.lua",
    }
    for _, url in ipairs(urls) do
        local mod = HttpFetchLua(url)
        if type(mod) == "table" and type(mod.GetAsset) == "function" then
            LucideDirect = mod
            break
        end
    end
end

local function RegisterIconMap(map)
    if type(map) ~= "table" then return end
    for k, v in pairs(map) do
        if type(k) == "string" and (type(v) == "string" or type(v) == "table") then
            local lower = string.lower(k)
            FallbackRegistry[lower] = v
            local stripped = lower:gsub("^lucide[%-%_:]", "")
            FallbackRegistry[stripped] = v
            FallbackRegistry[stripped:gsub("_", "-")] = v
        end
    end
end

local function EnsureFallbackIcons()
    if FallbackAttempted then return end
    FallbackAttempted = true

    local sources = {
        "https://raw.githubusercontent.com/dawid-scripts/Fluent/master/src/Icons.lua",
        "https://raw.githubusercontent.com/Footagesus/Icons/main/lucide/dist/Icons.lua",
    }

    for _, url in ipairs(sources) do
        local res = HttpFetchLua(url)
        if type(res) == "table" then
            if type(res.Assets) == "table" then
                RegisterIconMap(res.Assets)
            elseif type(res.Icons) == "table" then
                RegisterIconMap(res.Icons)
            elseif type(res.icons) == "table" then
                RegisterIconMap(res.icons)
            else
                RegisterIconMap(res)
            end
            if next(FallbackRegistry) ~= nil then
                break
            end
        end
    end
end

local function NormalizeIconName(name)
    if type(name) ~= "string" then return nil end
    local trimmed = name:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" then return nil end
    if trimmed:find("^rbxassetid://") or trimmed:find("^http") then
        return trimmed, true
    end
    local lower = string.lower(trimmed):gsub("^lucide[%-%_:]", "")
    return lower, false
end

local function LookupSingleIcon(key)
    -- 1. Modern spritesheet via deividcomsono/lucide-roblox-direct
    EnsureLucideDirect()
    if LucideDirect then
        local ok, asset = pcall(LucideDirect.GetAsset, key)
        if not ok then
            ok, asset = pcall(LucideDirect.GetAsset, LucideDirect, key)
        end
        if ok and asset then
            return asset
        end
    end

    -- 2. Individual rbxassetid fallback via Fluent / Footagesus
    EnsureFallbackIcons()
    return FallbackRegistry[key]
        or FallbackRegistry[key:gsub("_", "-")]
        or FallbackRegistry["lucide-" .. key]
end

function Uranium:GetIcon(name)
    local key, isRawUrl = NormalizeIconName(name)
    if not key then return nil end
    if isRawUrl then return key end

    local found = LookupSingleIcon(key)
    if found then return found end

    local aliases = IconAliases[key]
    if aliases then
        for _, alt in ipairs(aliases) do
            local altFound = LookupSingleIcon(alt)
            if altFound then return altFound end
        end
    end
    return nil
end

local function ToVector2(val)
    if typeof(val) == "Vector2" then
        return val
    elseif type(val) == "table" and val[1] and val[2] then
        return Vector2.new(val[1], val[2])
    end
    return Vector2.new(0, 0)
end

local function ApplyIcon(imageLabel, iconName, color)
    imageLabel.ScaleType = Enum.ScaleType.Fit
    if color then
        imageLabel.ImageColor3 = color
    end

    local data = Uranium:GetIcon(iconName)
    if type(data) == "string" then
        imageLabel.Image = data
        imageLabel.ImageRectOffset = Vector2.new(0, 0)
        imageLabel.ImageRectSize = Vector2.new(0, 0)
        imageLabel.Visible = true
        return true
    elseif type(data) == "table" then
        local img = data.Url or data.url or data.Image or data.image or data.Id or data.id or data[1]
        if type(img) == "number" then
            img = "rbxassetid://" .. tostring(img)
        end
        if type(img) == "string" and img ~= "" then
            imageLabel.Image = img
            imageLabel.ImageRectOffset = ToVector2(data.ImageRectOffset or data.rectOffset)
            imageLabel.ImageRectSize = ToVector2(data.ImageRectSize or data.rectSize)
            imageLabel.Visible = true
            return true
        end
    end

    imageLabel.Image = ""
    imageLabel.Visible = false
    return false
end

-- ============================================================================
-- UTILITIES
-- ============================================================================
local function Create(className, props, children)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if children then
        for _, child in ipairs(children) do
            child.Parent = inst
        end
    end
    return inst
end

local function Tween(inst, duration, props, style, direction)
    local info = TweenInfo.new(
        duration or 0.18,
        style or Enum.EasingStyle.Quint,
        direction or Enum.EasingDirection.Out
    )
    local t = TweenService:Create(inst, info, props)
    t:Play()
    return t
end

local function AddCorner(parent, radius)
    return Create("UICorner", {
        CornerRadius = UDim.new(0, radius or 10),
        Parent = parent,
    })
end

local function AddStroke(parent, color, thickness, transparency)
    return Create("UIStroke", {
        Color = color or Uranium.Theme.CardStroke,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = parent,
    })
end

local function AddCardGlow(cardFrame, cardStroke, cornerRadius, accentColor)
    local glowColor = accentColor or Uranium.Theme.AccentGlow
    local radius = cornerRadius or 14

    -- Full-size rounded overlay matching exact card UICorner (no square corners sticking out)
    local glowLayer = Create("Frame", {
        Name = "GlowOverlay",
        BackgroundColor3 = glowColor,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        Position = UDim2.fromScale(0, 0),
        ZIndex = 1,
        Parent = cardFrame,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(0, radius) }),
        Create("UIGradient", {
            Rotation = 90,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, glowColor),
                ColorSequenceKeypoint.new(0.42, Uranium.Theme.AccentDark),
                ColorSequenceKeypoint.new(1, Uranium.Theme.CardBg),
            }),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.56),
                NumberSequenceKeypoint.new(0.36, 0.84),
                NumberSequenceKeypoint.new(0.75, 1),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }),
    })

    -- Soft top spotlight accent line safely inset from rounded corners
    Create("Frame", {
        Name = "TopHighlight",
        BackgroundColor3 = Uranium.Theme.Accent,
        BorderSizePixel = 0,
        Size = UDim2.new(0.66, 0, 0, 2),
        Position = UDim2.new(0.17, 0, 0, 0),
        ZIndex = 2,
        Parent = glowLayer,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
        Create("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.5, 0.3),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }),
    })

    -- Lime-tinted top stroke fading into dark border
    if cardStroke then
        cardStroke.Color = Color3.fromRGB(255, 255, 255)
        Create("UIGradient", {
            Rotation = 90,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 158, 48)),
                ColorSequenceKeypoint.new(0.45, Uranium.Theme.CardStroke),
                ColorSequenceKeypoint.new(1, Uranium.Theme.CardStroke),
            }),
            Parent = cardStroke,
        })
    end
end

local function GetSafeGuiParent()
    if gethui then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local ok, cg = pcall(function()
        return CoreGui
    end)
    if ok and cg then
        local test = pcall(function()
            local f = Instance.new("Folder")
            f.Parent = cg
            f:Destroy()
        end)
        if test then return cg end
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local function RoundNumber(num, decimals)
    local mult = 10 ^ (decimals or 0)
    return math.floor(num * mult + 0.5) / mult
end

local function FormatKeyName(key)
    if not key then return "None" end
    if typeof(key) == "EnumItem" then
        local n = key.Name
        local map = {
            RightControl = "RCtrl",
            LeftControl = "LCtrl",
            RightShift = "RShift",
            LeftShift = "LShift",
            RightAlt = "RAlt",
            LeftAlt = "LAlt",
            MouseButton1 = "MB1",
            MouseButton2 = "MB2",
            MouseButton3 = "MB3",
        }
        return map[n] or n
    end
    return tostring(key)
end

local function ColorToHex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function HexToColor(hex)
    hex = hex:gsub("#", "")
    if #hex == 6 then
        local r = tonumber(hex:sub(1, 2), 16)
        local g = tonumber(hex:sub(3, 4), 16)
        local b = tonumber(hex:sub(5, 6), 16)
        if r and g and b then
            return Color3.fromRGB(r, g, b)
        end
    end
    return nil
end

-- ============================================================================
-- NOTIFICATIONS SYSTEM
-- ============================================================================
local NotifyHolder = nil

local function EnsureNotifyHolder(screenGui)
    if NotifyHolder and NotifyHolder.Parent then return NotifyHolder end
    NotifyHolder = Create("Frame", {
        Name = "Notifications",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -336, 1, -24),
        AnchorPoint = Vector2.new(0, 1),
        Size = UDim2.new(0, 316, 0, 500),
        ZIndex = 100,
        Parent = screenGui,
    }, {
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Padding = UDim.new(0, 10),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    return NotifyHolder
end

function Uranium:Notify(config)
    config = config or {}
    if not self._ScreenGui or not self._ScreenGui.Parent then return end

    local holder = EnsureNotifyHolder(self._ScreenGui)
    local title = config.Title or "Uranium"
    local content = config.Content or ""
    local duration = config.Duration or 4
    local nType = config.Type or "Info"

    local accent = Uranium.Theme.Accent
    local defaultIcon = "sparkles"
    if nType == "Success" then
        accent = Uranium.Theme.Positive
        defaultIcon = "check-circle"
    elseif nType == "Warning" then
        accent = Uranium.Theme.Warning
        defaultIcon = "alert-triangle"
    elseif nType == "Error" then
        accent = Uranium.Theme.Negative
        defaultIcon = "x-circle"
    end

    local toast = Create("Frame", {
        Name = "Toast",
        BackgroundColor3 = Uranium.Theme.CardBg,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = true,
        BackgroundTransparency = 1,
        ZIndex = 101,
        Parent = holder,
    })
    AddCorner(toast, 12)
    local stroke = AddStroke(toast, Uranium.Theme.CardStroke, 1, 1)

    -- Rounded left accent pill safely inset from corners
    local accentBar = Create("Frame", {
        BackgroundColor3 = accent,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 1, -20),
        Position = UDim2.new(0, 0, 0, 10),
        ZIndex = 103,
        Parent = toast,
    })
    AddCorner(accentBar, 2)

    local inner = Create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 102,
        Parent = toast,
    }, {
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 12),
            PaddingBottom = UDim.new(0, 15),
            PaddingLeft = UDim.new(0, 16),
            PaddingRight = UDim.new(0, 14),
        }),
    })

    local iconBadge = Create("Frame", {
        BackgroundColor3 = Uranium.Theme.ElementBg,
        Size = UDim2.fromOffset(30, 30),
        Position = UDim2.fromOffset(0, 1),
        ZIndex = 103,
        Parent = inner,
    })
    AddCorner(iconBadge, 8)
    AddStroke(iconBadge, Uranium.Theme.ElementStroke, 1)

    local iconImg = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 104,
        Parent = iconBadge,
    })
    ApplyIcon(iconImg, config.Icon or defaultIcon, accent)

    Create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(40, 0),
        Size = UDim2.new(1, -40, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 103,
        Parent = inner,
    }, {
        Create("UIListLayout", {
            Padding = UDim.new(0, 3),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
        Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            FontFace = Uranium.Fonts.Bold,
            Text = title,
            TextColor3 = Uranium.Theme.TextPrimary,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 103,
        }),
        Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            FontFace = Uranium.Fonts.Regular,
            Text = content,
            TextColor3 = Uranium.Theme.TextSecondary,
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = content ~= "",
            ZIndex = 103,
        }),
    })

    -- Inset rounded bottom progress line
    local progressWrap = Create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 12, 1, -4),
        Size = UDim2.new(1, -24, 0, 2),
        ZIndex = 104,
        Parent = toast,
    })

    local progress = Create("Frame", {
        BackgroundColor3 = accent,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 104,
        Parent = progressWrap,
    })
    AddCorner(progress, 2)

    Tween(toast, 0.22, { BackgroundTransparency = 0 })
    Tween(stroke, 0.22, { Transparency = 0 })
    Tween(progress, duration, { Size = UDim2.new(0, 0, 1, 0) }, Enum.EasingStyle.Linear)

    task.delay(duration, function()
        if not toast or not toast.Parent then return end
        Tween(toast, 0.2, { BackgroundTransparency = 1 })
        Tween(stroke, 0.2, { Transparency = 1 })
        Tween(accentBar, 0.2, { BackgroundTransparency = 1 })
        task.wait(0.22)
        if toast and toast.Parent then
            toast:Destroy()
        end
    end)
end

-- ============================================================================
-- CREATE WINDOW
-- ============================================================================
function Uranium:CreateWindow(config)
    config = config or {}
    EnsureLucideDirect()

    if config.Accent and typeof(config.Accent) == "Color3" then
        Uranium.Theme.Accent = config.Accent
        Uranium.Theme.AccentGlow = config.Accent
    end

    local windowTitle = config.Title or "Uranium"
    local toggleKey = config.ToggleKey or Enum.KeyCode.RightControl
    local defaultSize = config.Size or UDim2.fromOffset(900, 565)
    local sidebarExpandedW = 216
    local sidebarCollapsedW = 64
    local sidebarCollapsed = false
    local isVisible = true

    local Connections = {}
    local function Track(conn)
        table.insert(Connections, conn)
        return conn
    end

    local ScreenGui = Create("ScreenGui", {
        Name = "UraniumUI_" .. tostring(math.random(1000, 9999)),
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        Parent = GetSafeGuiParent(),
    })
    Uranium._ScreenGui = ScreenGui

    -- Main Outer Container
    local MainFrame = Create("Frame", {
        Name = "MainFrame",
        BackgroundColor3 = Uranium.Theme.WindowBg,
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = defaultSize,
        ClipsDescendants = false,
        ZIndex = 2,
        Parent = ScreenGui,
    })
    AddCorner(MainFrame, 16)
    AddStroke(MainFrame, Uranium.Theme.WindowStroke, 1)

    -- Soft ambient drop shadow behind MainFrame
    Create("ImageLabel", {
        Name = "DropShadow",
        BackgroundTransparency = 1,
        Image = "rbxassetid://6015897843",
        ImageColor3 = Color3.fromRGB(0, 0, 0),
        ImageTransparency = 0.45,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Size = UDim2.new(1, 52, 1, 52),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 1,
        Parent = MainFrame,
    })

    local UIScale = Create("UIScale", {
        Scale = 0.96,
        Parent = MainFrame,
    })
    Tween(UIScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    -- ========================================================================
    -- FIXED LEFT SIDEBAR (Floating Inset Panel - Draggable Only)
    -- ========================================================================
    local Sidebar = Create("Frame", {
        Name = "Sidebar",
        BackgroundColor3 = Uranium.Theme.SidebarBg,
        Position = UDim2.fromOffset(10, 10),
        Size = UDim2.new(0, sidebarExpandedW, 1, -20),
        ClipsDescendants = true,
        ZIndex = 5,
        Parent = MainFrame,
    })
    AddCorner(Sidebar, 13)
    AddStroke(Sidebar, Uranium.Theme.SidebarStroke, 1)

    -- Sidebar Brand Header
    local BrandHeader = Create("Frame", {
        Name = "BrandHeader",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 56),
        ZIndex = 6,
        Parent = Sidebar,
    })

    local BrandBadge = Create("Frame", {
        Name = "BrandBadge",
        BackgroundColor3 = Uranium.Theme.Accent,
        Position = UDim2.fromOffset(16, 15),
        Size = UDim2.fromOffset(26, 26),
        ZIndex = 7,
        Parent = BrandHeader,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
        Create("UIGradient", {
            Rotation = 45,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(217, 249, 157)),
                ColorSequenceKeypoint.new(0.5, Uranium.Theme.Accent),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(77, 124, 15)),
            }),
        }),
    })

    local BrandIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 8,
        Parent = BrandBadge,
    })
    ApplyIcon(BrandIcon, config.LogoIcon or "zap", Color3.fromRGB(16, 22, 10))

    local BrandTitle = Create("TextLabel", {
        Name = "BrandTitle",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(50, 0),
        Size = UDim2.new(1, -92, 1, 0),
        FontFace = Uranium.Fonts.Bold,
        Text = windowTitle,
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 7,
        Parent = BrandHeader,
    })

    local CollapseBtn = Create("TextButton", {
        Name = "CollapseButton",
        BackgroundColor3 = Uranium.Theme.ElementBg,
        BackgroundTransparency = 0.4,
        Position = UDim2.new(1, -40, 0.5, -13),
        Size = UDim2.fromOffset(26, 26),
        Text = "",
        AutoButtonColor = false,
        ZIndex = 7,
        Parent = BrandHeader,
    })
    AddCorner(CollapseBtn, 7)
    AddStroke(CollapseBtn, Uranium.Theme.ElementStroke, 1, 0.4)

    local CollapseIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 8,
        Parent = CollapseBtn,
    })
    ApplyIcon(CollapseIcon, "panel-left", Uranium.Theme.TextSecondary)

    -- Sidebar Tabs Scroll Area
    local SidebarScroll = Create("ScrollingFrame", {
        Name = "TabScroll",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 58),
        Size = UDim2.new(1, 0, 1, -138),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Color3.fromRGB(65, 70, 65),
        ZIndex = 6,
        Parent = Sidebar,
    }, {
        Create("UIPadding", {
            PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 10),
            PaddingTop = UDim.new(0, 2),
            PaddingBottom = UDim.new(0, 10),
        }),
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 4),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    -- Sidebar Bottom User Account Section
    local UserFooter = Create("Frame", {
        Name = "UserFooter",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 1, -78),
        Size = UDim2.new(1, 0, 0, 78),
        ZIndex = 6,
        Parent = Sidebar,
    })

    Create("Frame", {
        Name = "Divider",
        BackgroundColor3 = Uranium.Theme.SidebarStroke,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -24, 0, 1),
        ZIndex = 6,
        Parent = UserFooter,
    })

    local UserAccountHeading = Create("TextLabel", {
        Name = "UserHeading",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(14, 10),
        Size = UDim2.new(1, -28, 0, 14),
        FontFace = Uranium.Fonts.Medium,
        Text = "User Account",
        TextColor3 = Uranium.Theme.TextMuted,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 7,
        Parent = UserFooter,
    })

    local AvatarFrame = Create("ImageLabel", {
        Name = "Avatar",
        BackgroundColor3 = Uranium.Theme.ElementBg,
        Position = UDim2.fromOffset(14, 32),
        Size = UDim2.fromOffset(34, 34),
        Image = "",
        ZIndex = 7,
        Parent = UserFooter,
    })
    AddCorner(AvatarFrame, 10)
    AddStroke(AvatarFrame, Uranium.Theme.ElementStroke, 1)

    task.spawn(function()
        if LocalPlayer then
            local ok, thumb = pcall(function()
                return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
            end)
            if ok and thumb and AvatarFrame and AvatarFrame.Parent then
                AvatarFrame.Image = thumb
            end
        end
    end)

    local UserInfoBox = Create("Frame", {
        Name = "UserInfo",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(56, 33),
        Size = UDim2.new(1, -92, 0, 32),
        ZIndex = 7,
        Parent = UserFooter,
    }, {
        Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            FontFace = Uranium.Fonts.Bold,
            Text = (LocalPlayer and LocalPlayer.DisplayName) or "Player",
            TextColor3 = Uranium.Theme.TextPrimary,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 7,
        }),
        Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 16),
            Size = UDim2.new(1, 0, 0, 14),
            FontFace = Uranium.Fonts.Regular,
            Text = (LocalPlayer and ("#USR-" .. tostring(LocalPlayer.UserId))) or "#USR-0000",
            TextColor3 = Uranium.Theme.TextMuted,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 7,
        }),
    })

    local UserMoreBtn = Create("TextButton", {
        Name = "UserMore",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -34, 0, 36),
        Size = UDim2.fromOffset(24, 24),
        Text = "",
        AutoButtonColor = false,
        ZIndex = 7,
        Parent = UserFooter,
    })
    local UserMoreIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(15, 15),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 8,
        Parent = UserMoreBtn,
    })
    ApplyIcon(UserMoreIcon, "more-vertical", Uranium.Theme.TextMuted)

    UserMoreBtn.MouseButton1Click:Connect(function()
        if setclipboard and LocalPlayer then
            pcall(setclipboard, tostring(LocalPlayer.UserId))
            Uranium:Notify({
                Title = "User ID Copied",
                Content = "Copied #" .. tostring(LocalPlayer.UserId) .. " to clipboard.",
                Type = "Success",
                Duration = 2.5,
            })
        elseif LocalPlayer then
            Uranium:Notify({
                Title = "Account Info",
                Content = string.format("%s (@%s)", LocalPlayer.DisplayName, LocalPlayer.Name),
                Type = "Info",
                Duration = 2.5,
            })
        end
    end)

    -- ========================================================================
    -- RIGHT WORKSPACE AREA (Fixed TopBar + Dynamic Tab Pages)
    -- ========================================================================
    local Workspace = Create("Frame", {
        Name = "Workspace",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(sidebarExpandedW + 22, 10),
        Size = UDim2.new(1, -(sidebarExpandedW + 32), 1, -20),
        ZIndex = 5,
        Parent = MainFrame,
    })

    -- Fixed Top Bar
    local TopBar = Create("Frame", {
        Name = "TopBar",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 52),
        ZIndex = 6,
        Parent = Workspace,
    })

    local PageTitle = Create("TextLabel", {
        Name = "PageTitle",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(2, 0),
        Size = UDim2.new(1, -380, 1, 0),
        FontFace = Uranium.Fonts.Bold,
        Text = "Overview",
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 23,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 6,
        Parent = TopBar,
    })

    local TopRight = Create("Frame", {
        Name = "TopRight",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, 0, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(365, 38),
        ZIndex = 7,
        Parent = TopBar,
    }, {
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    -- Search Pill
    local SearchPill = Create("Frame", {
        Name = "SearchPill",
        BackgroundColor3 = Uranium.Theme.CardBg,
        Size = UDim2.fromOffset(224, 36),
        LayoutOrder = 1,
        ZIndex = 7,
        Parent = TopRight,
    })
    AddCorner(SearchPill, 18)
    local SearchStroke = AddStroke(SearchPill, Uranium.Theme.CardStroke, 1)

    local SearchIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.fromOffset(15, 15),
        ZIndex = 8,
        Parent = SearchPill,
    })
    ApplyIcon(SearchIcon, "search", Uranium.Theme.TextMuted)

    local SearchBox = Create("TextBox", {
        Name = "SearchInput",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(34, 0),
        Size = UDim2.new(1, -60, 1, 0),
        FontFace = Uranium.Fonts.Regular,
        PlaceholderText = "Search anything",
        PlaceholderColor3 = Uranium.Theme.TextMuted,
        Text = "",
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        ZIndex = 8,
        Parent = SearchPill,
    })

    local ClearSearchBtn = Create("TextButton", {
        Name = "ClearSearch",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -26, 0.5, -10),
        Size = UDim2.fromOffset(20, 20),
        Text = "",
        Visible = false,
        AutoButtonColor = false,
        ZIndex = 8,
        Parent = SearchPill,
    })
    local ClearSearchIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(13, 13),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 9,
        Parent = ClearSearchBtn,
    })
    ApplyIcon(ClearSearchIcon, "x", Uranium.Theme.TextMuted)

    local function CreateTopIconButton(iconName, order, hoverColor, onClick)
        local btn = Create("TextButton", {
            BackgroundColor3 = Uranium.Theme.CardBg,
            Size = UDim2.fromOffset(36, 36),
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = order,
            ZIndex = 7,
            Parent = TopRight,
        })
        AddCorner(btn, 18)
        local st = AddStroke(btn, Uranium.Theme.CardStroke, 1)

        local img = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(16, 16),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            ZIndex = 8,
            Parent = btn,
        })
        ApplyIcon(img, iconName, Uranium.Theme.TextSecondary)

        btn.MouseEnter:Connect(function()
            Tween(btn, 0.14, { BackgroundColor3 = Uranium.Theme.CardHover })
            Tween(img, 0.14, { ImageColor3 = hoverColor or Uranium.Theme.TextPrimary })
            Tween(st, 0.14, { Color = Uranium.Theme.ElementStroke })
        end)
        btn.MouseLeave:Connect(function()
            Tween(btn, 0.14, { BackgroundColor3 = Uranium.Theme.CardBg })
            Tween(img, 0.14, { ImageColor3 = Uranium.Theme.TextSecondary })
            Tween(st, 0.14, { Color = Uranium.Theme.CardStroke })
        end)
        btn.MouseButton1Click:Connect(function()
            if onClick then onClick() end
        end)
        return btn
    end

    local PagesHolder = Create("Frame", {
        Name = "PagesHolder",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 60),
        Size = UDim2.new(1, 0, 1, -60),
        ClipsDescendants = true,
        ZIndex = 5,
        Parent = Workspace,
    })

    -- ========================================================================
    -- SMOOTH WINDOW DRAGGING (Sidebar + TopBar)
    -- ========================================================================
    local dragging = false
    local dragStart, startPos

    local function BindDragHandle(handle)
        handle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = MainFrame.Position
            end
        end)
    end

    BindDragHandle(Sidebar)
    BindDragHandle(TopBar)

    Track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end))

    Track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    -- ========================================================================
    -- WINDOW STATE & CONTROLLER
    -- ========================================================================
    local Window = {
        _Tabs = {},
        _Categories = {},
        _ActiveTab = nil,
        _CategoryOrder = 0,
        _Keybinds = {},
    }

    function Window:Toggle(forceState)
        if forceState ~= nil then
            isVisible = forceState
        else
            isVisible = not isVisible
        end

        if isVisible then
            MainFrame.Visible = true
            Tween(UIScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        else
            Tween(UIScale, 0.16, { Scale = 0.94 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
            task.delay(0.16, function()
                if not isVisible and MainFrame then
                    MainFrame.Visible = false
                end
            end)
        end
    end

    function Window:Unload()
        for _, conn in ipairs(Connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(Connections)
        if ScreenGui and ScreenGui.Parent then
            ScreenGui:Destroy()
        end
        if GlobalEnv.__URANIUM_ACTIVE == Window then
            GlobalEnv.__URANIUM_ACTIVE = nil
        end
    end

    CreateTopIconButton("refresh-cw", 2, Uranium.Theme.Accent, function()
        SearchBox.Text = ""
        if config.OnRefresh then
            task.spawn(config.OnRefresh)
        end
        Uranium:Notify({
            Title = "Refreshed",
            Content = "Interface state synchronized.",
            Type = "Success",
            Duration = 2,
        })
    end)

    CreateTopIconButton("minus", 3, Uranium.Theme.TextPrimary, function()
        Window:Toggle(false)
        Uranium:Notify({
            Title = windowTitle .. " Minimized",
            Content = "Press " .. FormatKeyName(toggleKey) .. " to reopen.",
            Type = "Info",
            Duration = 3,
        })
    end)

    CreateTopIconButton("power", 4, Uranium.Theme.Negative, function()
        Window:Unload()
    end)

    -- Global Keybind Listener
    Track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        local key = input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode or input.UserInputType
        if key == toggleKey then
            Window:Toggle()
            return
        end
        for _, kb in ipairs(Window._Keybinds) do
            if kb.Key == key then
                kb.OnPress()
            end
        end
    end))

    Track(UserInputService.InputEnded:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        local key = input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode or input.UserInputType
        for _, kb in ipairs(Window._Keybinds) do
            if kb.Key == key and kb.OnRelease then
                kb.OnRelease()
            end
        end
    end))

    -- Sidebar Collapse Animation
    local function SetSidebarCollapsed(state)
        sidebarCollapsed = state
        local targetW = sidebarCollapsed and sidebarCollapsedW or sidebarExpandedW

        Tween(Sidebar, 0.24, { Size = UDim2.new(0, targetW, 1, -20) })
        Tween(Workspace, 0.24, {
            Position = UDim2.fromOffset(targetW + 22, 10),
            Size = UDim2.new(1, -(targetW + 32), 1, -20),
        })

        BrandTitle.Visible = not sidebarCollapsed
        BrandBadge.Visible = not sidebarCollapsed
        UserAccountHeading.Visible = not sidebarCollapsed
        UserInfoBox.Visible = not sidebarCollapsed
        UserMoreBtn.Visible = not sidebarCollapsed

        Tween(CollapseBtn, 0.22, {
            Position = sidebarCollapsed and UDim2.new(0.5, -13, 0.5, -13) or UDim2.new(1, -40, 0.5, -13),
        })
        Tween(AvatarFrame, 0.22, {
            Position = sidebarCollapsed and UDim2.new(0.5, -17, 0, 24) or UDim2.fromOffset(14, 32),
        })

        for _, cat in pairs(Window._Categories) do
            cat._HeaderLabel.Visible = not sidebarCollapsed
        end
        for _, tab in ipairs(Window._Tabs) do
            tab._Label.Visible = not sidebarCollapsed
        end
    end

    CollapseBtn.MouseButton1Click:Connect(function()
        SetSidebarCollapsed(not sidebarCollapsed)
    end)

    -- Live Search Filter
    local function ApplySearchFilter()
        local query = string.lower(SearchBox.Text or "")
        ClearSearchBtn.Visible = query ~= ""

        local active = Window._ActiveTab
        if not active then return end

        for _, sec in ipairs(active._Sections) do
            if query == "" then
                sec._Card.Visible = true
                for _, item in ipairs(sec._Items) do
                    item.Frame.Visible = true
                end
            else
                local anyMatch = string.find(string.lower(sec._Title), query, 1, true) ~= nil
                for _, item in ipairs(sec._Items) do
                    local match = anyMatch or (string.find(item.SearchText, query, 1, true) ~= nil)
                    item.Frame.Visible = match
                    if match then anyMatch = true end
                end
                sec._Card.Visible = anyMatch
            end
        end

        for _, statRow in ipairs(active._StatRows) do
            statRow.Visible = (query == "")
        end
    end

    SearchBox.Focused:Connect(function()
        Tween(SearchStroke, 0.15, { Color = Uranium.Theme.Accent })
        Tween(SearchIcon, 0.15, { ImageColor3 = Uranium.Theme.Accent })
    end)
    SearchBox.FocusLost:Connect(function()
        Tween(SearchStroke, 0.15, { Color = Uranium.Theme.CardStroke })
        Tween(SearchIcon, 0.15, { ImageColor3 = Uranium.Theme.TextMuted })
    end)
    SearchBox:GetPropertyChangedSignal("Text"):Connect(ApplySearchFilter)
    ClearSearchBtn.MouseButton1Click:Connect(function()
        SearchBox.Text = ""
    end)

    -- ========================================================================
    -- TAB SWITCHING
    -- ========================================================================
    local function SelectTab(tabObj)
        if Window._ActiveTab == tabObj then return end

        for _, t in ipairs(Window._Tabs) do
            local isTarget = (t == tabObj)
            t._Page.Visible = isTarget

            if isTarget then
                Tween(t._Button, 0.18, { BackgroundColor3 = Uranium.Theme.ActiveTabBg, BackgroundTransparency = 0 })
                Tween(t._Label, 0.18, { TextColor3 = Uranium.Theme.ActiveTabText })
                Tween(t._IconPill, 0.18, { BackgroundTransparency = 0.2 })
                Tween(t._Icon, 0.18, { ImageColor3 = Color3.fromRGB(20, 32, 10) })
                t._Label.FontFace = Uranium.Fonts.Bold
            else
                Tween(t._Button, 0.18, { BackgroundColor3 = Uranium.Theme.ElementBg, BackgroundTransparency = 1 })
                Tween(t._Label, 0.18, { TextColor3 = Uranium.Theme.TextSecondary })
                Tween(t._IconPill, 0.18, { BackgroundTransparency = 1 })
                Tween(t._Icon, 0.18, { ImageColor3 = Uranium.Theme.TextMuted })
                t._Label.FontFace = Uranium.Fonts.Medium
            end
        end

        Window._ActiveTab = tabObj
        PageTitle.Text = tabObj._PageTitle
        ApplySearchFilter()
    end

    -- ========================================================================
    -- CATEGORY & TAB CREATION API
    -- ========================================================================
    local function CreateTabInternal(categoryObj, tabConfig)
        tabConfig = tabConfig or {}
        local tabName = tabConfig.Name or "Tab"
        local tabTitle = tabConfig.Title or tabName
        local tabIcon = tabConfig.Icon or "layout-dashboard"

        local tabBtn = Create("TextButton", {
            Name = "Tab_" .. tabName,
            BackgroundColor3 = Uranium.Theme.ElementBg,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 38),
            Text = "",
            AutoButtonColor = false,
            ZIndex = 7,
            Parent = categoryObj._TabsHolder,
        })
        AddCorner(tabBtn, 10)

        local iconPill = Create("Frame", {
            Name = "IconPill",
            BackgroundColor3 = Color3.fromRGB(184, 240, 92),
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(9, 7),
            Size = UDim2.fromOffset(24, 24),
            ZIndex = 8,
            Parent = tabBtn,
        })
        AddCorner(iconPill, 7)

        local iconImg = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(15, 15),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            ZIndex = 9,
            Parent = iconPill,
        })
        ApplyIcon(iconImg, tabIcon, Uranium.Theme.TextMuted)

        local label = Create("TextLabel", {
            Name = "TabLabel",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(42, 0),
            Size = UDim2.new(1, -50, 1, 0),
            FontFace = Uranium.Fonts.Medium,
            Text = tabName,
            TextColor3 = Uranium.Theme.TextSecondary,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Visible = not sidebarCollapsed,
            ZIndex = 8,
            Parent = tabBtn,
        })

        -- Tab Page ScrollingFrame
        local Page = Create("ScrollingFrame", {
            Name = "Page_" .. tabName,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Color3.fromRGB(68, 74, 68),
            Visible = false,
            ZIndex = 5,
            Parent = PagesHolder,
        }, {
            Create("UIPadding", {
                PaddingTop = UDim.new(0, 2),
                PaddingBottom = UDim.new(0, 14),
                PaddingLeft = UDim.new(0, 2),
                PaddingRight = UDim.new(0, 8),
            }),
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                Padding = UDim.new(0, 12),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        -- Two-Column Bento Container
        local ColumnsWrap = Create("Frame", {
            Name = "ColumnsWrap",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            LayoutOrder = 20,
            Visible = false,
            ZIndex = 5,
            Parent = Page,
        })

        local LeftCol = Create("Frame", {
            Name = "LeftColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0.5, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 5,
            Parent = ColumnsWrap,
        })
        local LeftLayout = Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 12),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = LeftCol,
        })

        local RightCol = Create("Frame", {
            Name = "RightColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0.5, 6, 0, 0),
            Size = UDim2.new(0.5, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 5,
            Parent = ColumnsWrap,
        })
        local RightLayout = Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 12),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = RightCol,
        })

        local function SyncColumnsHeight()
            local h = math.max(LeftLayout.AbsoluteContentSize.Y, RightLayout.AbsoluteContentSize.Y)
            ColumnsWrap.Size = UDim2.new(1, 0, 0, h)
        end
        LeftLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(SyncColumnsHeight)
        RightLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(SyncColumnsHeight)

        local Tab = {
            _Button = tabBtn,
            _Label = label,
            _Icon = iconImg,
            _IconPill = iconPill,
            _Page = Page,
            _PageTitle = tabTitle,
            _Sections = {},
            _StatRows = {},
            _LeftCount = 0,
            _RightCount = 0,
            _FullOrder = 30,
        }

        tabBtn.MouseEnter:Connect(function()
            if Window._ActiveTab ~= Tab then
                Tween(tabBtn, 0.14, { BackgroundTransparency = 0.45 })
                Tween(label, 0.14, { TextColor3 = Uranium.Theme.TextPrimary })
            end
        end)
        tabBtn.MouseLeave:Connect(function()
            if Window._ActiveTab ~= Tab then
                Tween(tabBtn, 0.14, { BackgroundTransparency = 1 })
                Tween(label, 0.14, { TextColor3 = Uranium.Theme.TextSecondary })
            end
        end)
        tabBtn.MouseButton1Click:Connect(function()
            SelectTab(Tab)
        end)

        -- ====================================================================
        -- KPI / STAT ROW
        -- ====================================================================
        function Tab:AddStatRow()
            local rowFrame = Create("Frame", {
                Name = "StatRow",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 136),
                LayoutOrder = 10 + #Tab._StatRows,
                ZIndex = 5,
                Parent = Page,
            }, {
                Create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    Padding = UDim.new(0, 12),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }),
            })
            table.insert(Tab._StatRows, rowFrame)

            local cards = {}
            local StatRow = {}

            local function ReflowCards()
                local count = #cards
                if count == 0 then return end
                local totalGap = 12 * (count - 1)
                for _, c in ipairs(cards) do
                    c.Size = UDim2.new(1 / count, -(totalGap / count), 1, 0)
                end
            end

            function StatRow:AddStat(sConfig)
                sConfig = sConfig or {}
                local card = Create("Frame", {
                    Name = "StatCard",
                    BackgroundColor3 = Uranium.Theme.CardBg,
                    Size = UDim2.new(1, 0, 1, 0),
                    ClipsDescendants = true,
                    ZIndex = 6,
                    Parent = rowFrame,
                })
                AddCorner(card, 14)
                local stroke = AddStroke(card, Uranium.Theme.CardStroke, 1)

                if sConfig.Glow then
                    AddCardGlow(card, stroke, 14)
                end

                local content = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 7,
                    Parent = card,
                }, {
                    Create("UIPadding", {
                        PaddingTop = UDim.new(0, 14),
                        PaddingBottom = UDim.new(0, 14),
                        PaddingLeft = UDim.new(0, 16),
                        PaddingRight = UDim.new(0, 16),
                    }),
                })

                -- Top Icon Badge
                local iconBox = Create("Frame", {
                    BackgroundColor3 = sConfig.Glow and Color3.fromRGB(48, 62, 26) or Uranium.Theme.ElementBg,
                    Size = UDim2.fromOffset(32, 32),
                    ZIndex = 8,
                    Parent = content,
                })
                AddCorner(iconBox, 9)
                AddStroke(iconBox, sConfig.Glow and Color3.fromRGB(88, 114, 42) or Uranium.Theme.ElementStroke, 1)

                local sIcon = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(16, 16),
                    Position = UDim2.fromScale(0.5, 0.5),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    ZIndex = 9,
                    Parent = iconBox,
                })
                ApplyIcon(sIcon, sConfig.Icon or "activity", sConfig.Glow and Color3.fromRGB(220, 248, 148) or Uranium.Theme.TextSecondary)

                -- Subtle top-right kebab menu icon (matches dashboard aesthetic)
                local dotsIcon = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -16, 0, 8),
                    Size = UDim2.fromOffset(14, 14),
                    ZIndex = 8,
                    Parent = content,
                })
                ApplyIcon(dotsIcon, "more-vertical", Uranium.Theme.TextMuted)

                -- Metric Label
                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 44),
                    Size = UDim2.new(1, 0, 0, 16),
                    FontFace = Uranium.Fonts.Medium,
                    Text = sConfig.Title or "Metric",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 8,
                    Parent = content,
                })

                -- Big Value + Badge Row
                local valRow = Create("Frame", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 62),
                    Size = UDim2.new(1, 0, 0, 28),
                    ZIndex = 8,
                    Parent = content,
                }, {
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        Padding = UDim.new(0, 8),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })

                local valLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = tostring(sConfig.Value or "0"),
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 24,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    LayoutOrder = 1,
                    ZIndex = 8,
                    Parent = valRow,
                })

                local function ResolveBadgeColor(bType)
                    if bType == "Negative" or bType == "Error" then
                        return Uranium.Theme.Negative
                    elseif bType == "Warning" then
                        return Uranium.Theme.Warning
                    end
                    return Uranium.Theme.Positive
                end

                local badgeLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 0, 16),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = sConfig.Badge or "",
                    TextColor3 = ResolveBadgeColor(sConfig.BadgeType),
                    TextSize = 11,
                    Visible = (sConfig.Badge ~= nil and sConfig.Badge ~= ""),
                    LayoutOrder = 2,
                    ZIndex = 8,
                    Parent = valRow,
                })

                local subLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 93),
                    Size = UDim2.new(1, 0, 0, 15),
                    FontFace = Uranium.Fonts.Regular,
                    Text = sConfig.Subtext or "",
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 8,
                    Parent = content,
                })

                table.insert(cards, card)
                ReflowCards()

                local StatObj = {}
                function StatObj:SetValue(val)
                    valLbl.Text = tostring(val)
                end
                function StatObj:SetBadge(text, badgeType)
                    badgeLbl.Text = text or ""
                    badgeLbl.Visible = (text ~= nil and text ~= "")
                    if badgeType then
                        badgeLbl.TextColor3 = ResolveBadgeColor(badgeType)
                    end
                end
                function StatObj:SetSubtext(text)
                    subLbl.Text = text or ""
                end
                return StatObj
            end

            return StatRow
        end

        -- ====================================================================
        -- BENTO SECTION CARDS (Left / Right / Full)
        -- ====================================================================
        function Tab:AddSection(secConfig)
            secConfig = secConfig or {}
            local secTitle = secConfig.Title or "Section"
            local secSub = secConfig.Subtitle
            local side = secConfig.Side

            local parentCol
            if side == "Full" then
                parentCol = Page
            else
                ColumnsWrap.Visible = true
                if side == "Left" then
                    parentCol = LeftCol
                    Tab._LeftCount += 1
                elseif side == "Right" then
                    parentCol = RightCol
                    Tab._RightCount += 1
                else
                    if Tab._LeftCount <= Tab._RightCount then
                        parentCol = LeftCol
                        Tab._LeftCount += 1
                    else
                        parentCol = RightCol
                        Tab._RightCount += 1
                    end
                end
            end

            local card = Create("Frame", {
                Name = "Section_" .. secTitle,
                BackgroundColor3 = Uranium.Theme.CardBg,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                ClipsDescendants = true,
                LayoutOrder = (side == "Full") and Tab._FullOrder or (#Tab._Sections + 1),
                ZIndex = 6,
                Parent = parentCol,
            })
            if side == "Full" then
                Tab._FullOrder += 1
            end

            AddCorner(card, 14)
            local stroke = AddStroke(card, Uranium.Theme.CardStroke, 1)

            if secConfig.Glow then
                AddCardGlow(card, stroke, 14)
            end

            local body = Create("Frame", {
                Name = "Body",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                ZIndex = 7,
                Parent = card,
            }, {
                Create("UIPadding", {
                    PaddingTop = UDim.new(0, 14),
                    PaddingBottom = UDim.new(0, 14),
                    PaddingLeft = UDim.new(0, 16),
                    PaddingRight = UDim.new(0, 16),
                }),
                Create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Vertical,
                    Padding = UDim.new(0, 10),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }),
            })

            -- Section Card Header
            local headerRow = Create("Frame", {
                Name = "Header",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, secSub and 36 or 28),
                LayoutOrder = 0,
                ZIndex = 8,
                Parent = body,
            })

            local textOffsetX = 0
            if secConfig.Icon then
                local badge = Create("Frame", {
                    BackgroundColor3 = secConfig.Glow and Color3.fromRGB(48, 62, 26) or Uranium.Theme.ElementBg,
                    Size = UDim2.fromOffset(28, 28),
                    Position = UDim2.new(0, 0, 0.5, -14),
                    ZIndex = 8,
                    Parent = headerRow,
                })
                AddCorner(badge, 8)
                AddStroke(badge, secConfig.Glow and Color3.fromRGB(88, 114, 42) or Uranium.Theme.ElementStroke, 1)

                local img = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(15, 15),
                    Position = UDim2.fromScale(0.5, 0.5),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    ZIndex = 9,
                    Parent = badge,
                })
                ApplyIcon(img, secConfig.Icon, secConfig.Glow and Uranium.Theme.Accent or Uranium.Theme.TextSecondary)
                textOffsetX = 38
            end

            Create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(textOffsetX, secSub and 0 or 4),
                Size = UDim2.new(1, -textOffsetX, 0, 18),
                FontFace = Uranium.Fonts.Bold,
                Text = secTitle,
                TextColor3 = Uranium.Theme.TextPrimary,
                TextSize = 15,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 8,
                Parent = headerRow,
            })

            if secSub then
                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(textOffsetX, 19),
                    Size = UDim2.new(1, -textOffsetX, 0, 15),
                    FontFace = Uranium.Fonts.Regular,
                    Text = secSub,
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 8,
                    Parent = headerRow,
                })
            end

            Create("Frame", {
                BackgroundColor3 = Uranium.Theme.CardStroke,
                BackgroundTransparency = 0.45,
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 1),
                LayoutOrder = 1,
                ZIndex = 8,
                Parent = body,
            })

            local Section = {
                _Card = card,
                _Body = body,
                _Title = secTitle,
                _Items = {},
                _Order = 10,
            }
            table.insert(Tab._Sections, Section)

            local function RegisterItem(frame, searchText)
                Section._Order += 1
                frame.LayoutOrder = Section._Order
                table.insert(Section._Items, {
                    Frame = frame,
                    SearchText = string.lower(searchText or ""),
                })
            end

            -- ================================================================
            -- CONTROL: TOGGLE (with optional inline Keybind)
            -- ================================================================
            function Section:AddToggle(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Toggle"
                local desc = cfg.Description
                local value = cfg.Default == true
                local callback = cfg.Callback

                local row = Create("TextButton", {
                    Name = "Toggle_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, desc and 50 or 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(row, 9)
                AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)

                local textPadRight = cfg.Keybind and 112 or 58
                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, desc and 7 or 0),
                    Size = UDim2.new(1, -textPadRight, 0, desc and 18 or 38),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 9,
                    Parent = row,
                })

                if desc then
                    Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(12, 26),
                        Size = UDim2.new(1, -textPadRight, 0, 15),
                        FontFace = Uranium.Fonts.Regular,
                        Text = desc,
                        TextColor3 = Uranium.Theme.TextMuted,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 9,
                        Parent = row,
                    })
                end

                local switch = Create("Frame", {
                    BackgroundColor3 = value and Uranium.Theme.Accent or Color3.fromRGB(48, 52, 48),
                    Position = UDim2.new(1, -48, 0.5, -10),
                    Size = UDim2.fromOffset(38, 20),
                    ZIndex = 9,
                    Parent = row,
                })
                AddCorner(switch, 10)

                local knob = Create("Frame", {
                    BackgroundColor3 = value and Color3.fromRGB(16, 20, 12) or Color3.fromRGB(220, 224, 220),
                    Position = value and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
                    Size = UDim2.fromOffset(16, 16),
                    ZIndex = 10,
                    Parent = switch,
                })
                AddCorner(knob, 8)

                local ToggleObj = { Value = value }

                function ToggleObj:SetValue(state, silent)
                    value = state == true
                    ToggleObj.Value = value
                    Tween(switch, 0.16, {
                        BackgroundColor3 = value and Uranium.Theme.Accent or Color3.fromRGB(48, 52, 48),
                    })
                    Tween(knob, 0.16, {
                        Position = value and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
                        BackgroundColor3 = value and Color3.fromRGB(16, 20, 12) or Color3.fromRGB(220, 224, 220),
                    })
                    if not silent and callback then
                        task.spawn(callback, value)
                    end
                end

                function ToggleObj:GetValue()
                    return value
                end

                if cfg.Keybind then
                    local boundKey = cfg.Keybind
                    local listening = false
                    local kbBtn = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        Position = UDim2.new(1, -102, 0.5, -11),
                        Size = UDim2.fromOffset(46, 22),
                        FontFace = Uranium.Fonts.Bold,
                        Text = FormatKeyName(boundKey),
                        TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 11,
                        AutoButtonColor = false,
                        ZIndex = 10,
                        Parent = row,
                    })
                    AddCorner(kbBtn, 6)
                    AddStroke(kbBtn, Uranium.Theme.ElementStroke, 1)

                    local kbEntry = {
                        Key = boundKey,
                        OnPress = function()
                            if not listening then
                                ToggleObj:SetValue(not value)
                            end
                        end,
                    }
                    table.insert(Window._Keybinds, kbEntry)

                    kbBtn.MouseButton1Click:Connect(function()
                        if listening then return end
                        listening = true
                        kbBtn.Text = "..."
                        kbBtn.TextColor3 = Uranium.Theme.Accent
                        local conn
                        conn = UserInputService.InputBegan:Connect(function(inp)
                            if inp.UserInputType == Enum.UserInputType.Keyboard then
                                if inp.KeyCode == Enum.KeyCode.Escape or inp.KeyCode == Enum.KeyCode.Backspace then
                                    boundKey = nil
                                    kbEntry.Key = nil
                                    kbBtn.Text = "None"
                                else
                                    boundKey = inp.KeyCode
                                    kbEntry.Key = boundKey
                                    kbBtn.Text = FormatKeyName(boundKey)
                                end
                                kbBtn.TextColor3 = Uranium.Theme.TextSecondary
                                listening = false
                                conn:Disconnect()
                            end
                        end)
                    end)
                end

                row.MouseEnter:Connect(function()
                    Tween(row, 0.14, { BackgroundTransparency = 0.25 })
                end)
                row.MouseLeave:Connect(function()
                    Tween(row, 0.14, { BackgroundTransparency = 0.55 })
                end)
                row.MouseButton1Click:Connect(function()
                    ToggleObj:SetValue(not value)
                end)

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = ToggleObj
                end
                RegisterItem(row, title .. " " .. (desc or ""))
                return ToggleObj
            end

            -- ================================================================
            -- CONTROL: SLIDER
            -- ================================================================
            function Section:AddSlider(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Slider"
                local min = cfg.Min or 0
                local max = cfg.Max or 100
                local rounding = cfg.Rounding or 0
                local suffix = cfg.Suffix or ""
                local value = math.clamp(cfg.Default or min, min, max)
                local callback = cfg.Callback

                local box = Create("Frame", {
                    Name = "Slider_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 52),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(box, 9)
                AddStroke(box, Uranium.Theme.ElementStroke, 1, 0.55)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 8),
                    Size = UDim2.new(1, -90, 0, 16),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 9,
                    Parent = box,
                })

                local valLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -86, 0, 8),
                    Size = UDim2.fromOffset(74, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = tostring(RoundNumber(value, rounding)) .. suffix,
                    TextColor3 = Uranium.Theme.Accent,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 9,
                    Parent = box,
                })

                local track = Create("TextButton", {
                    Name = "Track",
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(0, 12, 0, 33),
                    Size = UDim2.new(1, -24, 0, 7),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = box,
                })
                AddCorner(track, 4)

                local initAlpha = (value - min) / math.max(max - min, 0.0001)
                local fill = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.Accent,
                    Size = UDim2.new(initAlpha, 0, 1, 0),
                    ZIndex = 10,
                    Parent = track,
                })
                AddCorner(fill, 4)

                local thumb = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.TextPrimary,
                    Position = UDim2.new(initAlpha, -6, 0.5, -6),
                    Size = UDim2.fromOffset(12, 12),
                    ZIndex = 11,
                    Parent = track,
                })
                AddCorner(thumb, 6)

                local SliderObj = { Value = value }
                local sliding = false

                function SliderObj:SetValue(v, silent)
                    value = RoundNumber(math.clamp(v, min, max), rounding)
                    SliderObj.Value = value
                    local alpha = (value - min) / math.max(max - min, 0.0001)
                    fill.Size = UDim2.new(alpha, 0, 1, 0)
                    thumb.Position = UDim2.new(alpha, -6, 0.5, -6)
                    valLbl.Text = tostring(value) .. suffix
                    if not silent and callback then
                        task.spawn(callback, value)
                    end
                end

                function SliderObj:GetValue()
                    return value
                end

                local function UpdateFromInput(inputPosX)
                    local rel = math.clamp((inputPosX - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
                    SliderObj:SetValue(min + (max - min) * rel)
                end

                track.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        sliding = true
                        UpdateFromInput(inp.Position.X)
                    end
                end)

                Track(UserInputService.InputChanged:Connect(function(inp)
                    if sliding and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
                        UpdateFromInput(inp.Position.X)
                    end
                end))

                Track(UserInputService.InputEnded:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        sliding = false
                    end
                end))

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = SliderObj
                end
                RegisterItem(box, title)
                return SliderObj
            end

            -- ================================================================
            -- CONTROL: DROPDOWN (Single & Multi-Select)
            -- ================================================================
            function Section:AddDropdown(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Dropdown"
                local values = cfg.Values or {}
                local multi = cfg.Multi == true
                local callback = cfg.Callback
                local opened = false

                local selected = multi and {} or cfg.Default
                if multi and type(cfg.Default) == "table" then
                    for _, v in ipairs(cfg.Default) do
                        selected[v] = true
                    end
                end

                local container = Create("Frame", {
                    Name = "Dropdown_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ClipsDescendants = true,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(container, 9)
                AddStroke(container, Uranium.Theme.ElementStroke, 1, 0.55)

                local headerBtn = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = container,
                })

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.48, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 10,
                    Parent = headerBtn,
                })

                local selLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0.48, 0, 0, 0),
                    Size = UDim2.new(0.52, -32, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    Text = "",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 10,
                    Parent = headerBtn,
                })

                local chevron = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -24, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                ApplyIcon(chevron, "chevron-down", Uranium.Theme.TextMuted)

                local tray = Create("Frame", {
                    Name = "Tray",
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 38),
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Visible = false,
                    ZIndex = 9,
                    Parent = container,
                }, {
                    Create("UIPadding", {
                        PaddingLeft = UDim.new(0, 8),
                        PaddingRight = UDim.new(0, 8),
                        PaddingBottom = UDim.new(0, 8),
                        PaddingTop = UDim.new(0, 2),
                    }),
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Vertical,
                        Padding = UDim.new(0, 4),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })

                local DropdownObj = { Value = selected }

                local function UpdateDisplay()
                    if multi then
                        local list = {}
                        for _, opt in ipairs(values) do
                            if selected[opt] then
                                table.insert(list, tostring(opt))
                            end
                        end
                        selLbl.Text = (#list > 0) and table.concat(list, ", ") or "None"
                    else
                        selLbl.Text = selected ~= nil and tostring(selected) or "Select..."
                    end
                end

                local optionButtons = {}
                local function RebuildOptions()
                    for _, b in ipairs(optionButtons) do b:Destroy() end
                    table.clear(optionButtons)

                    for _, opt in ipairs(values) do
                        local isSel = multi and (selected[opt] == true) or (selected == opt)
                        local optBtn = Create("TextButton", {
                            BackgroundColor3 = isSel and Uranium.Theme.AccentDark or Uranium.Theme.InputBg,
                            Size = UDim2.new(1, 0, 0, 30),
                            Text = "",
                            AutoButtonColor = false,
                            ZIndex = 10,
                            Parent = tray,
                        })
                        AddCorner(optBtn, 7)

                        Create("TextLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.fromOffset(10, 0),
                            Size = UDim2.new(1, -34, 1, 0),
                            FontFace = isSel and Uranium.Fonts.Bold or Uranium.Fonts.Regular,
                            Text = tostring(opt),
                            TextColor3 = isSel and Uranium.Theme.Accent or Uranium.Theme.TextSecondary,
                            TextSize = 12,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            TextTruncate = Enum.TextTruncate.AtEnd,
                            ZIndex = 11,
                            Parent = optBtn,
                        })

                        local checkImg = Create("ImageLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.new(1, -24, 0.5, -7),
                            Size = UDim2.fromOffset(14, 14),
                            ZIndex = 11,
                            Parent = optBtn,
                        })
                        ApplyIcon(checkImg, "check", Uranium.Theme.Accent)
                        checkImg.Visible = isSel

                        optBtn.MouseButton1Click:Connect(function()
                            if multi then
                                selected[opt] = not selected[opt]
                                DropdownObj.Value = selected
                                UpdateDisplay()
                                RebuildOptions()
                                if callback then task.spawn(callback, selected) end
                            else
                                selected = opt
                                DropdownObj.Value = selected
                                UpdateDisplay()
                                RebuildOptions()
                                opened = false
                                tray.Visible = false
                                Tween(chevron, 0.16, { Rotation = 0 })
                                if callback then task.spawn(callback, selected) end
                            end
                        end)

                        table.insert(optionButtons, optBtn)
                    end
                end

                function DropdownObj:SetValues(newValues)
                    values = newValues or {}
                    UpdateDisplay()
                    RebuildOptions()
                end

                function DropdownObj:SetValue(val, silent)
                    if multi and type(val) == "table" then
                        selected = {}
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                selected[v] = true
                            elseif v == true then
                                selected[k] = true
                            end
                        end
                    else
                        selected = val
                    end
                    DropdownObj.Value = selected
                    UpdateDisplay()
                    RebuildOptions()
                    if not silent and callback then
                        task.spawn(callback, selected)
                    end
                end

                function DropdownObj:GetValue()
                    return selected
                end

                headerBtn.MouseButton1Click:Connect(function()
                    opened = not opened
                    tray.Visible = opened
                    Tween(chevron, 0.18, { Rotation = opened and 180 or 0 })
                end)

                UpdateDisplay()
                RebuildOptions()

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = DropdownObj
                end
                RegisterItem(container, title .. " " .. table.concat(values, " "))
                return DropdownObj
            end

            -- ================================================================
            -- CONTROL: BUTTON
            -- ================================================================
            function Section:AddButton(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Button"
                local style = cfg.Style or "Secondary"
                local callback = cfg.Callback

                local baseBg = Uranium.Theme.ElementBg
                local hoverBg = Uranium.Theme.ElementHover
                local textCol = Uranium.Theme.TextPrimary
                local strokeCol = Uranium.Theme.ElementStroke

                if style == "Primary" then
                    baseBg = Uranium.Theme.Accent
                    hoverBg = Color3.fromRGB(182, 242, 74)
                    textCol = Color3.fromRGB(15, 20, 10)
                    strokeCol = Uranium.Theme.Accent
                elseif style == "Danger" then
                    baseBg = Color3.fromRGB(58, 26, 26)
                    hoverBg = Color3.fromRGB(78, 32, 32)
                    textCol = Color3.fromRGB(252, 165, 165)
                    strokeCol = Color3.fromRGB(110, 44, 44)
                end

                local btn = Create("TextButton", {
                    Name = "Button_" .. title,
                    BackgroundColor3 = baseBg,
                    Size = UDim2.new(1, 0, 0, 36),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(btn, 9)
                AddStroke(btn, strokeCol, 1, style == "Primary" and 0.4 or 0.35)

                local contentRow = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 9,
                    Parent = btn,
                }, {
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        HorizontalAlignment = Enum.HorizontalAlignment.Center,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        Padding = UDim.new(0, 7),
                    }),
                })

                if cfg.Icon then
                    local icon = Create("ImageLabel", {
                        BackgroundTransparency = 1,
                        Size = UDim2.fromOffset(15, 15),
                        ZIndex = 10,
                        Parent = contentRow,
                    })
                    ApplyIcon(icon, cfg.Icon, textCol)
                end

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = title,
                    TextColor3 = textCol,
                    TextSize = 13,
                    ZIndex = 10,
                    Parent = contentRow,
                })

                btn.MouseEnter:Connect(function()
                    Tween(btn, 0.14, { BackgroundColor3 = hoverBg })
                end)
                btn.MouseLeave:Connect(function()
                    Tween(btn, 0.14, { BackgroundColor3 = baseBg })
                end)
                btn.MouseButton1Click:Connect(function()
                    Tween(btn, 0.08, { BackgroundTransparency = 0.2 })
                    task.delay(0.09, function()
                        Tween(btn, 0.12, { BackgroundTransparency = 0 })
                    end)
                    if callback then task.spawn(callback) end
                end)

                RegisterItem(btn, title)
                return btn
            end

            -- ================================================================
            -- CONTROL: INPUT / TEXTBOX
            -- ================================================================
            function Section:AddInput(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Input"
                local placeholder = cfg.Placeholder or "Type here..."
                local numeric = cfg.Numeric == true
                local finished = cfg.Finished == true
                local value = cfg.Default or ""
                local callback = cfg.Callback

                local row = Create("Frame", {
                    Name = "Input_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 40),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(row, 9)
                AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.45, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 9,
                    Parent = row,
                })

                local field = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(0.45, 0, 0.5, -13),
                    Size = UDim2.new(0.55, -10, 0, 26),
                    ZIndex = 9,
                    Parent = row,
                })
                AddCorner(field, 7)
                local fieldStroke = AddStroke(field, Uranium.Theme.ElementStroke, 1)

                local box = Create("TextBox", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(8, 0),
                    Size = UDim2.new(1, -16, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    PlaceholderText = placeholder,
                    PlaceholderColor3 = Uranium.Theme.TextMuted,
                    Text = tostring(value),
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ClearTextOnFocus = false,
                    ZIndex = 10,
                    Parent = field,
                })

                local InputObj = { Value = value }

                function InputObj:SetValue(v, silent)
                    value = tostring(v or "")
                    InputObj.Value = value
                    box.Text = value
                    if not silent and callback then
                        task.spawn(callback, value)
                    end
                end

                function InputObj:GetValue()
                    return value
                end

                box.Focused:Connect(function()
                    Tween(fieldStroke, 0.14, { Color = Uranium.Theme.Accent })
                end)

                box.FocusLost:Connect(function(enterPressed)
                    Tween(fieldStroke, 0.14, { Color = Uranium.Theme.ElementStroke })
                    local txt = box.Text
                    if numeric then
                        txt = txt:gsub("[^%d%.%-]", "")
                        box.Text = txt
                    end
                    value = txt
                    InputObj.Value = value
                    if callback and (not finished or enterPressed) then
                        task.spawn(callback, value)
                    end
                end)

                if not finished then
                    box:GetPropertyChangedSignal("Text"):Connect(function()
                        local txt = box.Text
                        if numeric then
                            local clean = txt:gsub("[^%d%.%-]", "")
                            if clean ~= txt then
                                box.Text = clean
                                return
                            end
                        end
                        value = txt
                        InputObj.Value = value
                        if callback then task.spawn(callback, value) end
                    end)
                end

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = InputObj
                end
                RegisterItem(row, title .. " " .. placeholder)
                return InputObj
            end

            -- ================================================================
            -- CONTROL: KEYBIND
            -- ================================================================
            function Section:AddKeybind(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Keybind"
                local key = cfg.Default or Enum.KeyCode.F
                local mode = cfg.Mode or "Toggle"
                local callback = cfg.Callback
                local changedCallback = cfg.ChangedCallback
                local activeState = (mode == "Always")
                local listening = false

                local row = Create("Frame", {
                    Name = "Keybind_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 38),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(row, 9)
                AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -90, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = row,
                })

                local keyBtn = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(1, -76, 0.5, -12),
                    Size = UDim2.fromOffset(66, 24),
                    FontFace = Uranium.Fonts.Bold,
                    Text = FormatKeyName(key),
                    TextColor3 = Uranium.Theme.Accent,
                    TextSize = 11,
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = row,
                })
                AddCorner(keyBtn, 7)
                AddStroke(keyBtn, Uranium.Theme.ElementStroke, 1)

                local KeyObj = { Value = key }

                function KeyObj:GetState()
                    return mode == "Always" or activeState
                end

                function KeyObj:SetKey(newKey)
                    key = newKey
                    KeyObj.Value = key
                    keyBtn.Text = FormatKeyName(key)
                end

                local entry = {
                    Key = key,
                    OnPress = function()
                        if listening then return end
                        if mode == "Toggle" then
                            activeState = not activeState
                            if callback then task.spawn(callback, activeState) end
                        elseif mode == "Hold" then
                            activeState = true
                            if callback then task.spawn(callback, true) end
                        end
                    end,
                    OnRelease = function()
                        if mode == "Hold" and activeState then
                            activeState = false
                            if callback then task.spawn(callback, false) end
                        end
                    end,
                }
                table.insert(Window._Keybinds, entry)

                keyBtn.MouseButton1Click:Connect(function()
                    if listening then return end
                    listening = true
                    keyBtn.Text = "Press..."
                    local conn
                    conn = UserInputService.InputBegan:Connect(function(inp)
                        local chosen = nil
                        if inp.UserInputType == Enum.UserInputType.Keyboard then
                            chosen = (inp.KeyCode == Enum.KeyCode.Escape) and nil or inp.KeyCode
                        elseif inp.UserInputType == Enum.UserInputType.MouseButton2 or inp.UserInputType == Enum.UserInputType.MouseButton3 then
                            chosen = inp.UserInputType
                        end
                        if chosen ~= nil or inp.KeyCode == Enum.KeyCode.Escape then
                            key = chosen
                            KeyObj.Value = key
                            entry.Key = key
                            keyBtn.Text = FormatKeyName(key)
                            listening = false
                            conn:Disconnect()
                            if changedCallback then task.spawn(changedCallback, key) end
                        end
                    end)
                end)

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = KeyObj
                end
                RegisterItem(row, title)
                return KeyObj
            end

            -- ================================================================
            -- CONTROL: COLOR PICKER (Inline Expandable HSV + Hex)
            -- ================================================================
            function Section:AddColorPicker(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Color"
                local color = cfg.Default or Uranium.Theme.Accent
                local callback = cfg.Callback
                local h, s, v = Color3.toHSV(color)
                local opened = false

                local wrap = Create("Frame", {
                    Name = "ColorPicker_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ClipsDescendants = true,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(wrap, 9)
                AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)

                local topRow = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = wrap,
                })

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -60, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 10,
                    Parent = topRow,
                })

                local swatch = Create("Frame", {
                    BackgroundColor3 = color,
                    Position = UDim2.new(1, -44, 0.5, -10),
                    Size = UDim2.fromOffset(32, 20),
                    ZIndex = 10,
                    Parent = topRow,
                })
                AddCorner(swatch, 6)
                AddStroke(swatch, Color3.fromRGB(255, 255, 255), 1, 0.78)

                local pickerBody = Create("Frame", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 38),
                    Size = UDim2.new(1, 0, 0, 152),
                    Visible = false,
                    ZIndex = 9,
                    Parent = wrap,
                }, {
                    Create("UIPadding", {
                        PaddingLeft = UDim.new(0, 10),
                        PaddingRight = UDim.new(0, 10),
                        PaddingBottom = UDim.new(0, 10),
                    }),
                })

                -- Saturation / Value Box (all gradient layers share matching UICorner)
                local svBox = Create("TextButton", {
                    BackgroundColor3 = Color3.fromHSV(h, 1, 1),
                    Size = UDim2.new(1, 0, 0, 92),
                    Text = "",
                    AutoButtonColor = false,
                    ClipsDescendants = true,
                    ZIndex = 10,
                    Parent = pickerBody,
                })
                AddCorner(svBox, 7)

                local whiteGrad = Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 11,
                    Parent = svBox,
                }, {
                    Create("UICorner", { CornerRadius = UDim.new(0, 7) }),
                    Create("UIGradient", {
                        Transparency = NumberSequence.new(0, 1),
                    }),
                })

                local blackGrad = Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 12,
                    Parent = svBox,
                }, {
                    Create("UICorner", { CornerRadius = UDim.new(0, 7) }),
                    Create("UIGradient", {
                        Rotation = 90,
                        Transparency = NumberSequence.new(1, 0),
                    }),
                })

                local svCursor = Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Position = UDim2.new(s, -5, 1 - v, -5),
                    Size = UDim2.fromOffset(10, 10),
                    ZIndex = 13,
                    Parent = svBox,
                })
                AddCorner(svCursor, 5)
                AddStroke(svCursor, Color3.fromRGB(0, 0, 0), 1.5)

                local hueBar = Create("TextButton", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Position = UDim2.fromOffset(0, 100),
                    Size = UDim2.new(1, 0, 0, 12),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 10,
                    Parent = pickerBody,
                }, {
                    Create("UIGradient", {
                        Color = ColorSequence.new({
                            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
                            ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                            ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                            ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
                            ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                            ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
                        }),
                    }),
                })
                AddCorner(hueBar, 6)

                local hueCursor = Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Position = UDim2.new(h, -4, 0.5, -7),
                    Size = UDim2.fromOffset(8, 14),
                    ZIndex = 11,
                    Parent = hueBar,
                })
                AddCorner(hueCursor, 4)
                AddStroke(hueCursor, Color3.fromRGB(0, 0, 0), 1)

                local hexBox = Create("TextBox", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.fromOffset(0, 118),
                    Size = UDim2.new(1, 0, 0, 24),
                    FontFace = Uranium.Fonts.Medium,
                    Text = ColorToHex(color),
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 11,
                    ClearTextOnFocus = false,
                    ZIndex = 10,
                    Parent = pickerBody,
                })
                AddCorner(hexBox, 6)
                AddStroke(hexBox, Uranium.Theme.ElementStroke, 1)

                local ColorObj = { Value = color }

                local function ApplyHSV(silent)
                    color = Color3.fromHSV(h, s, v)
                    ColorObj.Value = color
                    swatch.BackgroundColor3 = color
                    svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                    svCursor.Position = UDim2.new(s, -5, 1 - v, -5)
                    hueCursor.Position = UDim2.new(h, -4, 0.5, -7)
                    hexBox.Text = ColorToHex(color)
                    if not silent and callback then
                        task.spawn(callback, color)
                    end
                end

                function ColorObj:SetValue(newColor, silent)
                    h, s, v = Color3.toHSV(newColor)
                    ApplyHSV(silent)
                end

                local dragSV, dragHue = false, false

                svBox.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                        dragSV = true
                        s = math.clamp((inp.Position.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
                        v = 1 - math.clamp((inp.Position.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
                        ApplyHSV()
                    end
                end)

                hueBar.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                        dragHue = true
                        h = math.clamp((inp.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
                        ApplyHSV()
                    end
                end)

                Track(UserInputService.InputChanged:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseMovement then
                        if dragSV then
                            s = math.clamp((inp.Position.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
                            v = 1 - math.clamp((inp.Position.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
                            ApplyHSV()
                        elseif dragHue then
                            h = math.clamp((inp.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
                            ApplyHSV()
                        end
                    end
                end))

                Track(UserInputService.InputEnded:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                        dragSV = false
                        dragHue = false
                    end
                end))

                hexBox.FocusLost:Connect(function()
                    local parsed = HexToColor(hexBox.Text)
                    if parsed then
                        ColorObj:SetValue(parsed)
                    else
                        hexBox.Text = ColorToHex(color)
                    end
                end)

                topRow.MouseButton1Click:Connect(function()
                    opened = not opened
                    pickerBody.Visible = opened
                end)

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = ColorObj
                end
                RegisterItem(wrap, title)
                return ColorObj
            end

            -- ================================================================
            -- CONTROL: PROGRESS / TELEMETRY BAR
            -- ================================================================
            function Section:AddProgress(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Progress"
                local max = cfg.Max or 100
                local val = math.clamp(cfg.Value or 0, 0, max)
                local suffix = cfg.Suffix or "%"
                local barColor = cfg.Color or Uranium.Theme.Accent

                local frame = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 32),
                    ZIndex = 8,
                    Parent = body,
                })

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, -60, 0, 16),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = frame,
                })

                local rightLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -60, 0, 0),
                    Size = UDim2.fromOffset(60, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = tostring(val) .. suffix,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 9,
                    Parent = frame,
                })

                local track = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.fromOffset(0, 22),
                    Size = UDim2.new(1, 0, 0, 7),
                    ZIndex = 9,
                    Parent = frame,
                })
                AddCorner(track, 4)

                local fill = Create("Frame", {
                    BackgroundColor3 = barColor,
                    Size = UDim2.new(val / math.max(max, 1), 0, 1, 0),
                    ZIndex = 10,
                    Parent = track,
                })
                AddCorner(fill, 4)

                local ProgObj = {}
                function ProgObj:SetValue(newVal, newMax)
                    if newMax then max = newMax end
                    val = math.clamp(newVal, 0, max)
                    Tween(fill, 0.2, { Size = UDim2.new(val / math.max(max, 1), 0, 1, 0) })
                    rightLbl.Text = tostring(RoundNumber(val, 1)) .. suffix
                end

                RegisterItem(frame, title)
                return ProgObj
            end

            -- ================================================================
            -- CONTROL: PARAGRAPH / LABEL / DIVIDER
            -- ================================================================
            function Section:AddParagraph(cfg)
                cfg = cfg or {}
                local pTitle = cfg.Title or "Info"
                local pContent = cfg.Content or ""

                local box = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 8,
                    Parent = body,
                }, {
                    Create("UIPadding", {
                        PaddingTop = UDim.new(0, 10),
                        PaddingBottom = UDim.new(0, 10),
                        PaddingLeft = UDim.new(0, 12),
                        PaddingRight = UDim.new(0, 12),
                    }),
                    Create("UIListLayout", {
                        Padding = UDim.new(0, 4),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })
                AddCorner(box, 9)
                AddStroke(box, Uranium.Theme.CardStroke, 1)

                local tLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = pTitle,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = box,
                })

                local cLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    FontFace = Uranium.Fonts.Regular,
                    Text = pContent,
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = box,
                })

                local PObj = {}
                function PObj:SetTitle(t) tLbl.Text = t end
                function PObj:SetContent(c) cLbl.Text = c end

                RegisterItem(box, pTitle .. " " .. pContent)
                return PObj
            end

            function Section:AddLabel(text)
                local lbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    FontFace = Uranium.Fonts.Regular,
                    Text = text or "",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 8,
                    Parent = body,
                })
                RegisterItem(lbl, text or "")
                return {
                    SetText = function(_, t) lbl.Text = t end,
                }
            end

            function Section:AddDivider()
                local div = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.CardStroke,
                    BackgroundTransparency = 0.4,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 1),
                    ZIndex = 8,
                    Parent = body,
                })
                Section._Order += 1
                div.LayoutOrder = Section._Order
                return div
            end

            return Section
        end

        table.insert(Window._Tabs, Tab)
        if #Window._Tabs == 1 then
            SelectTab(Tab)
        end

        return Tab
    end

    function Window:CreateCategory(name)
        name = name or "Main"
        if Window._Categories[name] then
            return Window._Categories[name]
        end

        Window._CategoryOrder += 1

        local catWrap = Create("Frame", {
            Name = "Category_" .. name,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = Window._CategoryOrder,
            ZIndex = 6,
            Parent = SidebarScroll,
        }, {
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                Padding = UDim.new(0, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        local headerLbl = Create("TextLabel", {
            Name = "Header",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 22),
            FontFace = Uranium.Fonts.Medium,
            Text = name,
            TextColor3 = Uranium.Theme.TextMuted,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = not sidebarCollapsed,
            LayoutOrder = 0,
            ZIndex = 7,
            Parent = catWrap,
        }, {
            Create("UIPadding", {
                PaddingLeft = UDim.new(0, 8),
                PaddingTop = UDim.new(0, 6),
            }),
        })

        local tabsHolder = Create("Frame", {
            Name = "Tabs",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 1,
            ZIndex = 6,
            Parent = catWrap,
        }, {
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                Padding = UDim.new(0, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        local Category = {
            _HeaderLabel = headerLbl,
            _TabsHolder = tabsHolder,
        }

        function Category:CreateTab(tabConfig)
            return CreateTabInternal(Category, tabConfig)
        end

        Window._Categories[name] = Category
        return Category
    end

    function Window:CreateTab(tabConfig)
        tabConfig = tabConfig or {}
        local cat = Window:CreateCategory(tabConfig.Category or "Main")
        return cat:CreateTab(tabConfig)
    end

    GlobalEnv.__URANIUM_ACTIVE = Window
    return Window
end

return Uranium
