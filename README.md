# Uranium UI

<p align="center">
  <img src=<img width="96" height="96" alt="image-removebg-preview" src="https://github.com/user-attachments/assets/e14a021e-85e1-4059-979c-97fdd50eaefa" /> />
</p>

<h1 align="center"># Uranium UI</h1>

<p align="center">
  Dark bento-style UI library for Roblox scripts. Built around a fixed draggable sidebar, live search bar, configurable stat cards, and modular addons (`ThemeManager`, `SaveManager`, `Watermark`, `KeybindList`).
</p>

<img width="955" height="691" alt="Captura de pantalla 2026-11-29 030715" src="https://github.com/user-attachments/assets/0e701326-bf50-4806-8998-33c98fff0fc9" />

## Executor Quick Start

### Run the full example
```lua
loadstring(game:HttpGet("[https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/examples/Example.lua](https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/examples/Example.lua)"))()
```

### Minimal script template
```lua
local repo = "[https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/](https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/)"
local Uranium = loadstring(game:HttpGet(repo .. "Uranium.lua"))()

local Window = Uranium:CreateWindow({
    Title = "Uranium",
    Logo = "rbxassetid://10734950309", -- Roblox asset ID, or nil to use LogoIcon
    ToggleKey = Enum.KeyCode.RightControl,
    UnlockMouse = true,
})

local Main = Window:CreateCategory("Main")
local Home = Main:CreateTab({ Name = "Overview", Title = "Dashboard", Icon = "layout-dashboard" })

local Stats = Home:AddStatRow()
Stats:AddActiveModulesStat({ Title = "Active Modules", Glow = true })

local Section = Home:AddSection({
    Title = "Movement",
    Icon = "zap",
    Side = "Left",
})

Section:AddToggle({
    Title = "Auto-Farm",
    Default = false,
    Keybind = Enum.KeyCode.G,
    Flag = "AutoFarm",
    Callback = function(state)
        print("AutoFarm:", state)
    end,
})

Section:AddSlider({
    Title = "WalkSpeed",
    Min = 16,
    Max = 200,
    Default = 16,
    Suffix = " ws",
    Flag = "WalkSpeed",
    Callback = function(val)
        local char = game.Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = val end
    end,
})
```

## Structure

```text
src/
├── Uranium.lua        # Core library
├── ThemeManager.lua   # Live color presets & custom JSON themes
├── SaveManager.lua    # Config save / load / delete / autoload
├── Watermark.lua      # Draggable FPS & Ping pill
└── KeybindList.lua    # Floating active modules HUD
examples/
└── Example.lua        # Full demo with all controls and addons
```

## API Overview

### Categories & Tabs
```lua
local Gameplay = Window:CreateCategory("Gameplay")
local Combat = Gameplay:CreateTab({ Name = "Combat", Icon = "crosshair" })

-- Shorthand without storing a category variable
local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings", Category = "System" })
```
Icons accept Lucide names (via `lucide-roblox-direct` with Fluent fallback) or raw `rbxassetid://` strings.

### Sections & Controls
`Tab:AddSection` supports `Side = "Left"`, `"Right"`, or `"Full"` (auto-balances when omitted) and optional `Glow = true`.

* `AddToggle({ Title, Description, Default, Keybind, CountAsModule, Flag, Callback })`
* `AddSlider({ Title, Min, Max, Default, Rounding, Suffix, Flag, Callback })`
* `AddDropdown({ Title, Values, Default, Multi, Flag, Callback })`
* `AddButton({ Title, Icon, Style, Callback })` — `Style`: `"Primary"`, `"Secondary"`, `"Danger"`
* `AddInput({ Title, Placeholder, Default, Numeric, Finished, Flag, Callback })`
* `AddKeybind({ Title, Default, Mode, Flag, Callback, ChangedCallback })` — `Mode`: `"Toggle"`, `"Hold"`, `"Always"`
* `AddColorPicker({ Title, Default, Flag, Callback })`
* `AddProgress({ Title, Value, Max, Suffix, Color })`
* `AddParagraph({ Title, Content })`, `AddLabel(text)`, `AddDivider()`

### Stat Cards & Action Menus
Top stat cards support a dropdown menu on their `⋮` button through `Menu` or `:SetMenu(...)`:
```lua
local PlayersStat = Stats:AddStat({
    Title = "Players",
    Value = #game.Players:GetPlayers(),
    Icon = "users",
})

PlayersStat:SetMenu({
    { Header = "SERVER" },
    { Title = "Copy JobId", Icon = "copy", Callback = function() setclipboard(game.JobId) end },
    { Divider = true },
    {
        Title = "Card Glow",
        Icon = "sparkles",
        KeepOpen = true,
        Checked = function() return PlayersStat:GetGlow() end,
        Callback = function() PlayersStat:SetGlow(not PlayersStat:GetGlow()) end,
    },
})
```

### Addons (Themes, Configs & HUDs)
```lua
local ThemeManager = loadstring(game:HttpGet(repo .. "ThemeManager.lua"))()
local SaveManager  = loadstring(game:HttpGet(repo .. "SaveManager.lua"))()
local Watermark    = loadstring(game:HttpGet(repo .. "Watermark.lua"))()
local KeybindList  = loadstring(game:HttpGet(repo .. "KeybindList.lua"))()

ThemeManager:SetLibrary(Uranium)
ThemeManager:SetFolder("Uranium")
ThemeManager:ApplyToTab(Settings)

SaveManager:SetLibrary(Uranium)
SaveManager:IgnoreThemeSettings()
SaveManager:SetFolder("Uranium/MyGame")
SaveManager:BuildConfigSection(Settings)
SaveManager:LoadAutoloadConfig()

Watermark:SetLibrary(Uranium)
Watermark:Create({ Title = "Uranium", ShowFPS = true, ShowPing = true })

KeybindList:SetLibrary(Uranium, Window)
KeybindList:Create({ Title = "Active Modules" })
```

### Helpers & Behavior
* Read or update any flagged control with `Uranium.Flags["FlagName"]:GetValue()` / `:SetValue(val)`.
* `Uranium:Notify({ Title, Content, Type, Duration })` (`"Info"`, `"Success"`, `"Warning"`, `"Error"`).
* `Window:Toggle()`, `Window:Unload()`, `Window:GetActiveModules()`, `Window:DisableAllModules()`.
* Right-clicking outside the window rotates the game camera normally while the UI stays open.
* The bottom-left footer `⋮` menu toggles between User Profile / Current Game and lets you censor your name or ID.
