local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local repo = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/"
local bust = "?t=" .. tostring(os.time())

local function LoadModule(file)
    local ok, res = pcall(function()
        local src = game:HttpGet(repo .. file .. bust)
        local fn, err = loadstring(src)
        assert(fn, err or ("Syntax error in " .. file))
        return fn()
    end)
    if not ok then
        warn("[Uranium] Error loading " .. file .. ": " .. tostring(res))
        return nil, res
    end
    return res
end

local Uranium      = assert(LoadModule("Uranium.lua"), "Failed to load Uranium.lua")
local ThemeManager = LoadModule("ThemeManager.lua")
local SaveManager  = LoadModule("SaveManager.lua")
local Watermark    = LoadModule("Watermark.lua")
local KeybindList  = LoadModule("KeybindList.lua")

local Window = Uranium:CreateWindow({
    Title = "Uranium",
    Logo = "rbxassetid://10734950309",
    LogoRound = true,
    UnlockMouse = true, -- Mantiene el cursor libre y visible hasta minimizar/cerrar
    ToggleKey = Enum.KeyCode.RightControl,
    Size = UDim2.fromOffset(900, 565),
})

local MainCat     = Window:CreateCategory("Main")
local GameplayCat = Window:CreateCategory("Gameplay")
local SystemCat   = Window:CreateCategory("System")

local DashboardTab = MainCat:CreateTab({ Name = "Overview", Title = "Dashboard", Icon = "layout-dashboard" })
local CombatTab    = GameplayCat:CreateTab({ Name = "Combat", Icon = "crosshair" })
local PlayerTab    = GameplayCat:CreateTab({ Name = "Movement", Icon = "zap" })
local VisualsTab   = GameplayCat:CreateTab({ Name = "Visuals", Icon = "eye" })
local SettingsTab  = SystemCat:CreateTab({ Name = "Settings", Icon = "settings" })

-- DASHBOARD
local Stats = DashboardTab:AddStatRow()
Stats:AddActiveModulesStat({ Title = "Active Modules", Icon = "cpu", Glow = true })

local PlayersStat = Stats:AddStat({
    Title = "Server Players",
    Value = tostring(#Players:GetPlayers()),
    Badge = "/" .. tostring(Players.MaxPlayers),
    Subtext = "Current Roblox instance",
    Icon = "users",
})

local FpsStat = Stats:AddStat({
    Title = "Client FPS",
    Value = "60",
    Badge = "Optimal",
    Subtext = "Real-time frame monitor",
    Icon = "activity",
})

task.spawn(function()
    local frames = 0
    local conn = RunService.RenderStepped:Connect(function() frames += 1 end)
    while task.wait(1) do
        FpsStat:SetValue(frames)
        FpsStat:SetBadge(frames >= 50 and "Optimal" or "Low", frames >= 50 and "Accent" or "Negative")
        PlayersStat:SetValue(#Players:GetPlayers())
        frames = 0
    end
    conn:Disconnect()
end)

local QuickSection = DashboardTab:AddSection({
    Title = "Quick Actions",
    Subtitle = "Core toggles & client utilities",
    Icon = "sparkles",
    Side = "Left",
})
QuickSection:AddToggle({ Title = "Anti-AFK Protection", Description = "Prevents idle kick", Default = true, Flag = "AntiAFK" })
QuickSection:AddToggle({ Title = "Auto-Farm Loop", Description = "Toggle with keybind", Default = false, Keybind = Enum.KeyCode.G, Flag = "AutoFarm" })
QuickSection:AddButton({
    Title = "Test Notification",
    Icon = "bell",
    Style = "Primary",
    Callback = function()
        Uranium:Notify({ Title = "Uranium v2.3", Content = "Todo funcionando correctamente.", Type = "Success", Duration = 3 })
    end,
})

local PerfSection = DashboardTab:AddSection({
    Title = "Session Telemetry",
    Subtitle = "Live client breakdown",
    Icon = "bar-chart-2",
    Side = "Right",
})
PerfSection:AddProgress({ Title = "Script Efficiency", Value = 94, Max = 100, Suffix = "%" })
PerfSection:AddParagraph({
    Title = "Uranium v2.3",
    Content = "Cursor desbloqueado y clics bloqueados al juego automáticamente mientras la UI está abierta.",
})

-- COMBAT / MOVEMENT / VISUALS
local AimSec = CombatTab:AddSection({ Title = "Targeting", Icon = "target", Side = "Left", Glow = true })
AimSec:AddToggle({ Title = "Silent Aim", Flag = "SilentAim", Keybind = Enum.KeyCode.Q })
AimSec:AddSlider({ Title = "FOV Radius", Min = 20, Max = 400, Default = 120, Suffix = "px", Flag = "FovSize" })
AimSec:AddDropdown({ Title = "Target Part", Values = { "Head", "HumanoidRootPart", "UpperTorso", "Closest" }, Default = "Head", Flag = "TargetPart" })

local FilterSec = CombatTab:AddSection({ Title = "Filters", Icon = "shield", Side = "Right" })
FilterSec:AddDropdown({ Title = "Checks", Values = { "Team Check", "Wall Check", "Forcefield Check", "Alive Check" }, Default = { "Team Check", "Alive Check" }, Multi = true, Flag = "CombatChecks" })
FilterSec:AddKeybind({ Title = "Triggerbot Key", Default = Enum.KeyCode.E, Mode = "Hold", Flag = "TriggerKey" })

local MoveSec = PlayerTab:AddSection({ Title = "Character Physics", Icon = "zap", Side = "Full" })
MoveSec:AddSlider({
    Title = "WalkSpeed", Min = 16, Max = 200, Default = 16, Suffix = " ws", Flag = "WalkSpeed",
    Callback = function(v)
        local char = Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = v end
    end,
})
MoveSec:AddSlider({
    Title = "JumpPower", Min = 50, Max = 250, Default = 50, Suffix = " jp", Flag = "JumpPower",
    Callback = function(v)
        local char = Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.UseJumpPower = true hum.JumpPower = v end
    end,
})

local EspSec = VisualsTab:AddSection({ Title = "ESP Settings", Icon = "eye", Side = "Left" })
EspSec:AddToggle({ Title = "Enable ESP", Default = false, Flag = "EspEnabled" })
EspSec:AddColorPicker({ Title = "ESP Color", Default = Color3.fromRGB(163, 230, 53), Flag = "EspColor" })
EspSec:AddInput({ Title = "Custom Tag", Placeholder = "Enter prefix...", Flag = "EspTag" })

-- ============================================================================
-- SETTINGS: THEMEMANAGER + SAVEMANAGER + WATERMARK + KEYBINDLIST
-- ============================================================================
if ThemeManager then
    local ok, err = pcall(function()
        ThemeManager:SetLibrary(Uranium)
        ThemeManager:SetFolder("Uranium")
        ThemeManager:ApplyToTab(SettingsTab)
    end)
    if not ok then
        warn("[Uranium] ThemeManager runtime error: " .. tostring(err))
        Uranium:Notify({ Title = "ThemeManager Error", Content = tostring(err), Type = "Error", Duration = 6 })
    end
else
    Uranium:Notify({ Title = "Falta ThemeManager.lua", Content = "Sube src/ThemeManager.lua a GitHub (respeta mayúsculas).", Type = "Error", Duration = 6 })
end

if SaveManager then
    local ok, err = pcall(function()
        SaveManager:SetLibrary(Uranium)
        SaveManager:IgnoreThemeSettings()
        SaveManager:SetFolder("Uranium/ExampleGame")
        SaveManager:BuildConfigSection(SettingsTab)
    end)
    if not ok then
        warn("[Uranium] SaveManager runtime error: " .. tostring(err))
        Uranium:Notify({ Title = "SaveManager Error", Content = tostring(err), Type = "Error", Duration = 6 })
    end
else
    Uranium:Notify({ Title = "Falta SaveManager.lua", Content = "Sube src/SaveManager.lua a GitHub (respeta mayúsculas).", Type = "Error", Duration = 6 })
end

local UiSec = SettingsTab:AddSection({ Title = "Interface", Icon = "sliders", Side = "Full" })

if Watermark then
    pcall(function()
        Watermark:SetLibrary(Uranium)
        Watermark:Create({
            Title = "Uranium v2.3",
            Logo = "rbxassetid://10734950309",
            ShowFPS = true,
            ShowPing = true,
            Visible = true,
        })
        UiSec:AddToggle({
            Title = "Show Watermark",
            Default = true,
            CountAsModule = false,
            Flag = "UI_ShowWatermark",
            Callback = function(v) Watermark:SetVisible(v) end,
        })
    end)
end

if KeybindList then
    pcall(function()
        KeybindList:SetLibrary(Uranium, Window)
        KeybindList:Create({
            Title = "Active Modules",
            Visible = true,
        })
        UiSec:AddToggle({
            Title = "Show Active Modules HUD",
            Default = true,
            CountAsModule = false,
            Flag = "UI_ShowKeybindList",
            Callback = function(v) KeybindList:SetVisible(v) end,
        })
    end)
end

UiSec:AddButton({
    Title = "Unload Uranium UI",
    Icon = "trash-2",
    Style = "Danger",
    Callback = function()
        Window:Unload()
    end,
})

if SaveManager then
    pcall(function()
        SaveManager:LoadAutoloadConfig()
    end)
end
