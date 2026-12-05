local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local StatsService = game:GetService("Stats")

local repo = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/feature/script-toolkit-v2.7/src/"
local bust = "?v=" .. tostring(os.time())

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
    Logo = "rbxassetid://86109037385872",
    LogoRound = true,
    UnlockMouse = true,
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

-- ============================================================================
-- DASHBOARD: KPIs CON MENÚS CONFIGURABLES EN LOS 3 PUNTOS (⋮)
-- ============================================================================
local Stats = DashboardTab:AddStatRow()

local ActiveStat = Stats:AddActiveModulesStat({
    Title = "Active Modules",
    Icon = "cpu",
    Glow = true,
})

local PlayersStat = Stats:AddStat({
    Title = "Server Players",
    Value = tostring(#Players:GetPlayers()),
    Badge = "/" .. tostring(Players.MaxPlayers),
    Subtext = "Current Roblox instance",
    Icon = "users",
})

local PerfStat = Stats:AddStat({
    Title = "Client FPS",
    Value = "60",
    Badge = "Optimal",
    Subtext = "Real-time frame monitor",
    Icon = "activity",
})

-- Menu 1: Active Modules
ActiveStat:SetMenu({
    { Header = "MODULES" },
    {
        Title = "Disable All Modules",
        Icon = "power",
        Style = "Danger",
        Callback = function()
            local n = Window:DisableAllModules()
            Uranium:Notify({
                Title = "Modules Disabled",
                Content = n > 0 and ("Turned off " .. tostring(n) .. " module(s).") or "No active modules to disable.",
                Type = n > 0 and "Warning" or "Info",
                Duration = 2.5,
            })
        end,
    },
    {
        Title = "Show Modules HUD",
        Icon = "list",
        KeepOpen = true,
        Checked = function() return KeybindList and KeybindList.Visible end,
        Callback = function()
            if KeybindList then
                local nextState = not KeybindList.Visible
                KeybindList:SetVisible(nextState)
                if Uranium.Flags.UI_ShowKeybindList then
                    Uranium.Flags.UI_ShowKeybindList:SetValue(nextState, true)
                end
            end
        end,
    },
    {
        Title = "Copy Active List",
        Icon = "copy",
        Callback = function()
            local count, _, names = Window:GetActiveModules()
            local txt = count > 0 and table.concat(names, ", ") or "None"
            if setclipboard then pcall(setclipboard, txt) end
            Uranium:Notify({ Title = "Active Modules", Content = txt, Type = "Info", Duration = 2.5 })
        end,
    },
    { Divider = true },
    {
        Title = "Card Glow",
        Icon = "sparkles",
        KeepOpen = true,
        Checked = function() return ActiveStat:GetGlow() end,
        Callback = function() ActiveStat:SetGlow(not ActiveStat:GetGlow()) end,
    },
})

-- Menu 2: Server Players
local function ServerHop()
    Uranium:Notify({ Title = "Server Hop", Content = "Searching for another server...", Type = "Info", Duration = 2.5 })
    local ok, data = pcall(function()
        local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
        return HttpService:JSONDecode(game:HttpGet(url))
    end)
    if ok and data and type(data.data) == "table" then
        for _, srv in ipairs(data.data) do
            if srv.id ~= game.JobId and srv.playing < srv.maxPlayers then
                TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, Players.LocalPlayer)
                return
            end
        end
    end
    Uranium:Notify({ Title = "Server Hop", Content = "No available server found.", Type = "Warning", Duration = 3 })
end

PlayersStat:SetMenu({
    { Header = "SERVER" },
    {
        Title = "Rejoin Server",
        Icon = "refresh-cw",
        Callback = function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, Players.LocalPlayer)
        end,
    },
    {
        Title = "Server Hop",
        Icon = "globe",
        Callback = ServerHop,
    },
    { Divider = true },
    {
        Title = "Copy JobId",
        Icon = "copy",
        Callback = function()
            if setclipboard then pcall(setclipboard, tostring(game.JobId)) end
            Uranium:Notify({ Title = "JobId Copied", Content = tostring(game.JobId), Type = "Success", Duration = 2.5 })
        end,
    },
    {
        Title = "Copy Join Script",
        Icon = "code",
        Callback = function()
            local joinCode = string.format(
                'game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s", game.Players.LocalPlayer)',
                game.PlaceId,
                tostring(game.JobId)
            )
            if setclipboard then pcall(setclipboard, joinCode) end
            Uranium:Notify({ Title = "Join Script Copied", Content = "Ready to paste in executor.", Type = "Success", Duration = 2.5 })
        end,
    },
    { Divider = true },
    {
        Title = "Card Glow",
        Icon = "sparkles",
        KeepOpen = true,
        Checked = function() return PlayersStat:GetGlow() end,
        Callback = function() PlayersStat:SetGlow(not PlayersStat:GetGlow()) end,
    },
})

-- Menu 3: Client Telemetry (FPS / Ping / RAM + FPS Cap)
local perfMode = "FPS"
local currentFpsCap = 0

local function ApplyFpsCap(cap)
    currentFpsCap = cap
    if setfpscap then
        pcall(setfpscap, cap)
        Uranium:Notify({
            Title = "FPS Cap Updated",
            Content = cap == 0 and "Uncapped FPS." or ("Locked to " .. tostring(cap) .. " FPS."),
            Type = "Success",
            Duration = 2,
        })
    else
        Uranium:Notify({ Title = "Unsupported", Content = "Your executor does not support setfpscap.", Type = "Warning", Duration = 2.5 })
    end
end

PerfStat:SetMenu({
    { Header = "METRIC MODE" },
    {
        Title = "Client FPS",
        Icon = "activity",
        KeepOpen = true,
        Checked = function() return perfMode == "FPS" end,
        Callback = function()
            perfMode = "FPS"
            PerfStat:SetTitle("Client FPS")
            PerfStat:SetIcon("activity")
            PerfStat:SetSubtext("Real-time frame monitor")
        end,
    },
    {
        Title = "Network Ping",
        Icon = "wifi",
        KeepOpen = true,
        Checked = function() return perfMode == "Ping" end,
        Callback = function()
            perfMode = "Ping"
            PerfStat:SetTitle("Network Ping")
            PerfStat:SetIcon("wifi")
            PerfStat:SetSubtext("Server latency in ms")
        end,
    },
    {
        Title = "Client Memory",
        Icon = "hard-drive",
        KeepOpen = true,
        Checked = function() return perfMode == "Memory" end,
        Callback = function()
            perfMode = "Memory"
            PerfStat:SetTitle("Client Memory")
            PerfStat:SetIcon("hard-drive")
            PerfStat:SetSubtext("Total Roblox RAM usage")
        end,
    },
    { Divider = true },
    { Header = "FPS CAP" },
    { Title = "60 FPS",  KeepOpen = true, Checked = function() return currentFpsCap == 60 end,  Callback = function() ApplyFpsCap(60) end },
    { Title = "144 FPS", KeepOpen = true, Checked = function() return currentFpsCap == 144 end, Callback = function() ApplyFpsCap(144) end },
    { Title = "240 FPS", KeepOpen = true, Checked = function() return currentFpsCap == 240 end, Callback = function() ApplyFpsCap(240) end },
    { Title = "Uncap",   KeepOpen = true, Checked = function() return currentFpsCap == 0 end,   Callback = function() ApplyFpsCap(0) end },
    { Divider = true },
    {
        Title = "Show Watermark",
        Icon = "eye",
        KeepOpen = true,
        Checked = function() return Watermark and Watermark.Visible end,
        Callback = function()
            if Watermark then
                local nextState = not Watermark.Visible
                Watermark:SetVisible(nextState)
                if Uranium.Flags.UI_ShowWatermark then
                    Uranium.Flags.UI_ShowWatermark:SetValue(nextState, true)
                end
            end
        end,
    },
    {
        Title = "Card Glow",
        Icon = "sparkles",
        KeepOpen = true,
        Checked = function() return PerfStat:GetGlow() end,
        Callback = function() PerfStat:SetGlow(not PerfStat:GetGlow()) end,
    },
})

-- Live Loop (It stops when Unload)
task.spawn(function()
    local frames = 0
    local conn = RunService.RenderStepped:Connect(function()
        frames += 1
    end)

    while not Window._Unloaded and task.wait(1) do
        if Window._Unloaded then break end
        PlayersStat:SetValue(#Players:GetPlayers())

        if perfMode == "FPS" then
            PerfStat:SetValue(frames)
            PerfStat:SetBadge(frames >= 50 and "Optimal" or "Low", frames >= 50 and "Accent" or "Negative")
        elseif perfMode == "Ping" then
            local ok, ping = pcall(function()
                return math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
            end)
            ping = ok and ping or 0
            PerfStat:SetValue(tostring(ping) .. " ms")
            PerfStat:SetBadge(
                ping <= 90 and "Good" or (ping <= 180 and "Fair" or "High"),
                ping <= 90 and "Accent" or (ping <= 180 and "Warning" or "Negative")
            )
        elseif perfMode == "Memory" then
            local ok, mem = pcall(function()
                return math.floor(StatsService:GetTotalMemoryUsageMb())
            end)
            mem = ok and mem or 0
            PerfStat:SetValue(tostring(mem) .. " MB")
            PerfStat:SetBadge(mem < 1500 and "Stable" or "Heavy", mem < 1500 and "Accent" or "Warning")
        end

        frames = 0
    end

    conn:Disconnect()
end)

-- ============================================================================
-- DASHBOARD SECTIONS
-- ============================================================================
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
        Uranium:Notify({ Title = "Uranium v2.7.0", Content = "Everything is working correctly.", Type = "Success", Duration = 3 })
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
    Title = "Uranium v2.7.0",
    Content = "Click the 3 dots on any top-level card to open its actions, or hold right-click outside the UI to move the camera.",
})

-- ============================================================================
-- COMBAT / MOVEMENT / VISUALS
-- ============================================================================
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
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower = v
        end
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
end

local UiSec = SettingsTab:AddSection({ Title = "Interface", Icon = "sliders", Side = "Full" })

if Watermark then
    pcall(function()
        Watermark:SetLibrary(Uranium)
        Watermark:Create({
            Title = "Uranium v2.7.0",
            Logo = "rbxassetid://86109037385872",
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

-- ============================================================================
-- CORE API / LIFECYCLE DEMO
-- ============================================================================
local AdvancedSec = SettingsTab:AddSection({
    Title = "Core API",
    Subtitle = "New controls, state events and lifecycle helpers",
    Icon = "layers",
    Side = "Full",
})

local Notes = AdvancedSec:AddTextArea({
    Title = "Session Notes",
    Description = "A multiline input with a live character counter.",
    Placeholder = "Write a short note...",
    Default = "Uranium UI",
    MaxCharacters = 180,
    CharacterCounter = true,
    Flag = "DemoNotes",
    Tooltip = { Text = "Saved in the current config", Position = "Top", Delay = 0.3 },
})

local Amount = AdvancedSec:AddNumericInput({
    Title = "Test Amount",
    Min = 0,
    Max = 500,
    Step = 5,
    Decimals = 0,
    Default = 25,
    Suffix = " units",
    Flag = "DemoAmount",
    Callback = function(value) print("Numeric value:", value) end,
})

local AdvancedFoldout = AdvancedSec:AddCollapsible({
    Title = "Dynamic controls",
    Icon = "sliders-horizontal",
    DefaultExpanded = false,
})
AdvancedFoldout:AddLabel("This content can be expanded without changing the existing Bento layout.")
AdvancedFoldout:AddButton({
    Title = "Show confirmation",
    Callback = function()
        Window:CreateDialog({
            Title = "Uranium Dialog",
            Description = "The dialog uses the current theme and can run custom callbacks.",
            Buttons = {
                { Title = "Continue", Primary = true, Callback = function() print("Dialog confirmed") end },
                { Title = "Cancel", Callback = function() print("Dialog cancelled") end },
            },
        })
    end,
})

-- ============================================================================
-- SCRIPT TOOLKIT DEMO: OPTIONS, GROUPS, COMMANDS, LISTS AND EXTENSIONS
-- ============================================================================

local ToolkitSec = SettingsTab:AddSection({
    Title = "Script Toolkit",
    Subtitle = "Advanced controls and actions for script settings",
    Icon = "command",
    Side = "Full",
})

local MasterSwitch
MasterSwitch = ToolkitSec:AddToggle({
    Title = "Enable advanced options",
    Description = "Controls the dependent settings below",
    Default = true,
    Flag = "ToolkitEnabled",
    ContextMenu = {
        { Title = "Enable", Callback = function() MasterSwitch:SetValue(true) end },
        { Title = "Disable", Style = "Danger", Callback = function() MasterSwitch:SetValue(false) end },
    },
})

local DependentAmount = ToolkitSec:AddStepper({
    Title = "Dependent amount",
    Min = 0,
    Max = 100,
    Default = 25,
    Step = 5,
    Flag = "ToolkitDependentAmount",
    Dependency = { Flag = "ToolkitEnabled", Value = true },
    DependencyOptions = { Mode = "Disable" },
})

local RadioMode = ToolkitSec:AddRadioGroup({
    Title = "Target mode",
    Options = {
        { Title = "Nearest", Value = "nearest" },
        { Title = "Farthest", Value = "farthest" },
        { Title = "Manual", Value = "manual" },
    },
    Default = "nearest",
    Flag = "ToolkitRadioMode",
    Callback = function(value) print("Target mode:", value) end,
})

local DisplayMode = ToolkitSec:AddSegmentedControl({
    Title = "Display mode",
    Options = { "Compact", "Normal", "Expanded" },
    Default = "Normal",
    Flag = "ToolkitDisplayMode",
    Callback = function(value) print("Display mode:", value) end,
})

local SearchTerm = ToolkitSec:AddSearchBox({
    Title = "Search target",
    Placeholder = "Enter at least 2 characters",
    Default = "",
    Flag = "ToolkitSearch",
    Validation = { MinLength = 2, MaxLength = 30 },
    OnValidationFailed = function(value, reason) print("Search validation:", reason) end,
    Callback = function(value) print("Search query:", value) end,
})

local SettingsGroup = ToolkitSec:AddGroupbox({
    Title = "Grouped script settings",
    Tooltip = "Controls can be grouped without changing the main Bento layout",
})
SettingsGroup:AddToggle({
    Title = "Auto reconnect",
    Default = false,
    Flag = "ToolkitAutoReconnect",
})
SettingsGroup:AddInput({
    Title = "Reconnect delay",
    Default = "5",
    Placeholder = "Seconds",
    Flag = "ToolkitReconnectDelay",
})
SettingsGroup:AddDropdown({
    Title = "Reconnect strategy",
    Values = { "Fast", "Balanced", "Safe" },
    Default = "Balanced",
    Flag = "ToolkitReconnectStrategy",
})

local OptionsTabbox = ToolkitSec:AddTabbox({ Title = "Script profiles" })
local GeneralTab = OptionsTabbox:AddTab("General")
GeneralTab:AddToggle({ Title = "Use profile A", Default = true, Flag = "ToolkitProfileA" })
GeneralTab:AddDropdown({
    Title = "Priority",
    Values = { "Low", "Medium", "High" },
    Default = "Medium",
    Flag = "ToolkitPriority",
})
local AdvancedTab = OptionsTabbox:AddTab("Advanced")
AdvancedTab:AddInput({
    Title = "Custom identifier",
    Default = "uranium",
    Flag = "ToolkitIdentifier",
})
AdvancedTab:AddButton({
    Title = "Print diagnostics",
    Callback = function()
        local diagnostics = Uranium:GetDiagnostics(Window)
        print("Uranium diagnostics:", diagnostics.Components, diagnostics.Connections)
    end,
})

local PlayerRows = {}
for _, player in ipairs(Players:GetPlayers()) do
    table.insert(PlayerRows, { Name = player.Name, UserId = player.UserId, DisplayName = player.DisplayName })
end
local PlayerTable = ToolkitSec:AddDataTable({
    Title = "Current players",
    Columns = {
        { Title = "Name", Key = "Name", Width = 0.42 },
        { Title = "Display name", Key = "DisplayName", Width = 0.38 },
        { Title = "User ID", Key = "UserId", Width = 0.20 },
    },
    Data = PlayerRows,
    Searchable = true,
    Sortable = true,
    Height = 120,
    Callback = function(row) print("Selected player:", row.Name, row.UserId) end,
    RowContextMenu = function(row)
        return {
            { Header = row.Name },
            { Title = "Print user ID", Callback = function() print(row.UserId) end },
        }
    end,
})

local function RefreshPlayerTable()
    local rows = {}
    for _, player in ipairs(Players:GetPlayers()) do
        table.insert(rows, { Name = player.Name, UserId = player.UserId, DisplayName = player.DisplayName })
    end
    PlayerTable:SetData(rows)
end
local playerAddedConnection = Players.PlayerAdded:Connect(RefreshPlayerTable)
local playerRemovingConnection = Players.PlayerRemoving:Connect(RefreshPlayerTable)

local ScriptTree = ToolkitSec:AddTreeView({
    Title = "Script options tree",
    Flag = "ToolkitTreeSelection",
    Height = 140,
    Nodes = {
        {
            Id = "movement", Title = "Movement", Children = {
                { Id = "speed", Title = "Speed settings", Value = "speed" },
                { Id = "jump", Title = "Jump settings", Value = "jump" },
            },
        },
        {
            Id = "utility", Title = "Utilities", Children = {
                { Id = "reconnect", Title = "Reconnect", Value = "reconnect" },
                { Id = "notifications", Title = "Notifications", Value = "notifications" },
            },
        },
    },
    Callback = function(node) print("Tree selection:", node.Title) end,
})

local ScriptLog = ToolkitSec:AddLog({
    Title = "Script log",
    Height = 110,
    MaxEntries = 100,
    DefaultText = "Script toolkit ready",
})
ScriptLog:Append("Advanced settings registered", "Success")

ToolkitSec:AddRichText({
    Title = "Developer note",
    Content = "<b>Script Toolkit</b> supports <font color='#A3E635'>commands</font>, nested options and validation.",
    RichText = true,
})

local CommandHandle = Window:RegisterCommand({
    Name = "Print script diagnostics",
    Description = "Print component and connection counts",
    Category = "Developer",
    Keywords = "debug diagnostics performance",
    Callback = function()
        local diagnostics = Uranium:GetDiagnostics(Window)
        local performance = Uranium:GetPerformanceStats()
        print("Components:", diagnostics.Components)
        print("Connections:", diagnostics.Connections)
        print("Callback errors:", performance.CallbackErrors)
    end,
})

ToolkitSec:AddButton({
    Title = "Open command palette (Ctrl + K)",
    Icon = "command",
    Callback = function() Window:OpenCommandPalette() end,
})

ToolkitSec:AddButton({
    Title = "Show actionable notification",
    Icon = "bell",
    Callback = function()
        Uranium:Notify({
            Title = "Script action",
            Content = "Choose what to do next.",
            Persistent = true,
            Actions = {
                { Title = "Log status", Callback = function() ScriptLog:Append("Notification action selected", "Info") end },
                { Title = "Dismiss", Primary = true, Callback = function(handle) handle:Dismiss() end },
            },
        })
    end,
})

-- Localized strings are opt-in; existing script text remains unchanged.
Uranium:RegisterLocale("en", { toolkit_ready = "Script toolkit ready" })
Uranium:RegisterLocale("es", { toolkit_ready = "Herramientas del script listas" })
Uranium:SetLocale("es")
ScriptLog:Append(Uranium:T("toolkit_ready"), "Success")

-- A local plugin can register and clean up its own component factories and events.
Window:LoadPlugin("ExampleScriptPlugin", {
    Init = function(library, context)
        context.On("CommandRegistered", function(command)
            ScriptLog:Append("Command registered: " .. command.Name, "Info")
        end)
        context.RegisterComponent("ScriptAction", function(componentContext, config)
            local button = componentContext.Create("TextButton", {
                BackgroundColor3 = componentContext.Theme.InputBg,
                Size = UDim2.new(1, 0, 0, 32),
                Text = tostring(config.Title or "Custom script action"),
                FontFace = library.Fonts.Medium,
                TextColor3 = componentContext.Theme.TextPrimary,
                TextSize = 11,
                ZIndex = 8,
                Parent = componentContext.Parent,
            })
            local control = { Type = "CustomAction", Value = false }
            local clickConnection = button.MouseButton1Click:Connect(function()
                control.Value = not control.Value
                button.Text = tostring(config.Title or "Custom script action") .. (control.Value and " [ON]" or " [OFF]")
                if config.Callback then library:SafeCallback("Custom ScriptAction", config.Callback, control.Value) end
            end)
            control._Connections = library:CreateConnectionManager()
            control._Connections:Add(clickConnection)
            function control:GetValue() return self.Value end
            function control:SetValue(value, silent)
                self.Value = value == true
                button.Text = tostring(config.Title or "Custom script action") .. (self.Value and " [ON]" or " [OFF]")
                if not silent and config.Callback then library:SafeCallback("Custom ScriptAction", config.Callback, self.Value) end
            end
            return { Frame = button, Control = control, SearchText = config.Title or "Custom script action" }
        end)
        return function()
            ScriptLog:Append("Example script plugin unloaded", "Info")
        end
    end,
})

local CustomAction = ToolkitSec:AddCustom("ScriptAction", {
    Title = "Custom registered action",
    Callback = function(enabled) ScriptLog:Append("Custom action: " .. tostring(enabled), "Info") end,
})

-- Optional history/autosave APIs. They are intentionally not started automatically.
-- local autoSave = SaveManager and SaveManager:StartAutosave(120, "Uranium Demo", Window)
-- local history = SaveManager and SaveManager:GetHistory("Uranium Demo")
-- Stop it manually with autoSave:Stop(), or it stops automatically when Window unloads.

local stateConnection = Uranium:On("StateChanged", function(flag, value, previous)
    print("[Uranium State]", flag, value, previous)
end)

local tabConnection = Window:On("TabChanged", function(newTab, previousTab)
    print("[Uranium Tab]", newTab and newTab._Name, previousTab and previousTab._Name)
end)

Window:OnUnload(function()
    if stateConnection then stateConnection:Disconnect() end
    if tabConnection then tabConnection:Disconnect() end
    if playerAddedConnection then playerAddedConnection:Disconnect() end
    if playerRemovingConnection then playerRemovingConnection:Disconnect() end
    if CommandHandle then CommandHandle:Destroy() end
    print("[Uranium] Window resources released")
end)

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
