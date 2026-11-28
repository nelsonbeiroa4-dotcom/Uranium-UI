local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Cambia la URL si prefieres cargarlo desde tu repo
local Uranium = loadstring(game:HttpGet("https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/Uranium.lua"))()

local Window = Uranium:CreateWindow({
    Title = "Uranium",
    LogoIcon = "radiation",
    ToggleKey = Enum.KeyCode.RightControl,
    Size = UDim2.fromOffset(900, 565),
})

-- Categorías en el sidebar (idéntico al estilo Main / Performance / System)
local MainCat = Window:CreateCategory("Main")
local GameplayCat = Window:CreateCategory("Gameplay")
local SystemCat = Window:CreateCategory("System")

local DashboardTab = MainCat:CreateTab({ Name = "Overview", Title = "Dashboard", Icon = "layout-dashboard" })
local CombatTab    = GameplayCat:CreateTab({ Name = "Combat", Icon = "crosshair" })
local PlayerTab    = GameplayCat:CreateTab({ Name = "Movement", Icon = "zap" })
local VisualsTab   = GameplayCat:CreateTab({ Name = "Visuals", Icon = "eye" })
local SettingsTab  = SystemCat:CreateTab({ Name = "Settings", Icon = "settings" })

-- ============================================================================
-- DASHBOARD: FILA DE KPIs + TARJETAS BENTO
-- ============================================================================
local Stats = DashboardTab:AddStatRow()

local ActiveModulesStat = Stats:AddStat({
    Title = "Active Modules",
    Value = "2",
    Badge = "+Live",
    BadgeType = "Positive",
    Subtext = "Running smoothly on client",
    Icon = "cpu",
    Glow = true, -- Resplandor verde Uranio en la primera tarjeta
})

local PlayersStat = Stats:AddStat({
    Title = "Server Players",
    Value = tostring(#Players:GetPlayers()),
    Badge = "/" .. tostring(Players.MaxPlayers),
    BadgeType = "Positive",
    Subtext = "Current Roblox instance",
    Icon = "users",
})

local FpsStat = Stats:AddStat({
    Title = "Client FPS",
    Value = "60",
    Badge = "Optimal",
    BadgeType = "Positive",
    Subtext = "Real-time frame monitor",
    Icon = "activity",
})

-- Actualización en tiempo real de FPS y jugadores
task.spawn(function()
    local frames = 0
    local conn = RunService.RenderStepped:Connect(function()
        frames += 1
    end)
    while task.wait(1) do
        FpsStat:SetValue(frames)
        FpsStat:SetBadge(frames >= 50 and "Optimal" or "Low", frames >= 50 and "Positive" or "Negative")
        PlayersStat:SetValue(#Players:GetPlayers())
        frames = 0
    end
    conn:Disconnect()
end)

-- Tarjetas Bento del Dashboard
local QuickSection = DashboardTab:AddSection({
    Title = "Quick Actions",
    Subtitle = "Core toggles & client utilities",
    Icon = "sparkles",
    Side = "Left",
})

QuickSection:AddToggle({
    Title = "Anti-AFK Protection",
    Description = "Prevents idle kick after 20 minutes",
    Default = true,
    Flag = "AntiAFK",
    Callback = function(v)
        Uranium:Notify({
            Title = "Anti-AFK",
            Content = v and "Enabled protection." or "Disabled protection.",
            Type = v and "Success" or "Info",
            Duration = 2,
        })
    end,
})

QuickSection:AddToggle({
    Title = "Auto-Farm Loop",
    Description = "Toggle with keybind or switch",
    Default = false,
    Keybind = Enum.KeyCode.G,
    Flag = "AutoFarm",
})

QuickSection:AddButton({
    Title = "Test Notification",
    Icon = "bell",
    Style = "Primary",
    Callback = function()
        Uranium:Notify({
            Title = "Uranium Active",
            Content = "All modules loaded with zero errors.",
            Type = "Success",
            Duration = 3,
        })
    end,
})

local PerfSection = DashboardTab:AddSection({
    Title = "Session Telemetry",
    Subtitle = "Live client breakdown",
    Icon = "bar-chart-2",
    Side = "Right",
})

local MemoryBar = PerfSection:AddProgress({
    Title = "Script Efficiency",
    Value = 94,
    Max = 100,
    Suffix = "%",
})

PerfSection:AddParagraph({
    Title = "Uranium v2.0",
    Content = "Usa la barra superior 'Search anything' para filtrar cualquier control en tiempo real, o arrastra la ventana desde el sidebar izquierdo.",
})

-- ============================================================================
-- COMBAT TAB
-- ============================================================================
local AimSec = CombatTab:AddSection({
    Title = "Targeting",
    Icon = "target",
    Side = "Left",
    Glow = true,
})

AimSec:AddToggle({ Title = "Silent Aim", Flag = "SilentAim", Keybind = Enum.KeyCode.Q })
AimSec:AddSlider({ Title = "FOV Radius", Min = 20, Max = 400, Default = 120, Suffix = "px", Flag = "FovSize" })
AimSec:AddDropdown({
    Title = "Target Part",
    Values = { "Head", "HumanoidRootPart", "UpperTorso", "Closest" },
    Default = "Head",
    Flag = "TargetPart",
})

local HitboxSec = CombatTab:AddSection({
    Title = "Filters",
    Icon = "shield",
    Side = "Right",
})

HitboxSec:AddDropdown({
    Title = "Checks",
    Values = { "Team Check", "Wall Check", "Forcefield Check", "Alive Check" },
    Default = { "Team Check", "Alive Check" },
    Multi = true,
    Flag = "CombatChecks",
})

HitboxSec:AddKeybind({
    Title = "Triggerbot Key",
    Default = Enum.KeyCode.E,
    Mode = "Hold",
    Flag = "TriggerKey",
})

-- ============================================================================
-- MOVEMENT TAB
-- ============================================================================
local MoveSec = PlayerTab:AddSection({ Title = "Character Physics", Icon = "zap", Side = "Full" })
MoveSec:AddSlider({
    Title = "WalkSpeed",
    Min = 16,
    Max = 200,
    Default = 16,
    Suffix = " ws",
    Flag = "WalkSpeed",
    Callback = function(v)
        local char = Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = v end
    end,
})
MoveSec:AddSlider({
    Title = "JumpPower",
    Min = 50,
    Max = 250,
    Default = 50,
    Suffix = " jp",
    Flag = "JumpPower",
    Callback = function(v)
        local char = Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower = v
        end
    end,
})

-- ============================================================================
-- VISUALS TAB
-- ============================================================================
local EspSec = VisualsTab:AddSection({ Title = "ESP Settings", Icon = "eye", Side = "Left" })
EspSec:AddToggle({ Title = "Enable ESP", Default = false, Flag = "EspEnabled" })
EspSec:AddColorPicker({ Title = "Accent Color", Default = Color3.fromRGB(163, 230, 53), Flag = "EspColor" })
EspSec:AddInput({ Title = "Custom Tag", Placeholder = "Enter prefix...", Flag = "EspTag" })

-- ============================================================================
-- SETTINGS TAB
-- ============================================================================
local SysSec = SettingsTab:AddSection({ Title = "Interface", Icon = "sliders", Side = "Full" })
SysSec:AddButton({
    Title = "Unload Uranium UI",
    Icon = "trash-2",
    Style = "Danger",
    Callback = function()
        Window:Unload()
    end,
})
