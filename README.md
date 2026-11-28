# Uranium UI

A premium, dark Roblox interface library written in Luau. Inspired by the supplied dashboard reference: charcoal surfaces, a bright selected navigation item, restrained lime accents and spacious cards.

## Quick start

```lua
local Uranium = loadstring(game:HttpGet("YOUR_RAW_LIBRARY_URL"))()

local Window = Uranium:CreateWindow({
    Brand = "Uranium",
    BrandSubtitle = "SCRIPT INTERFACE",
    Title = "Dashboard",
    Size = UDim2.fromOffset(940, 590),
    Accent = Color3.fromRGB(177, 255, 67),

    -- Map Lucide kebab-case icon names to Roblox uploaded image assets.
    Icons = {
        ["layout-dashboard"] = "rbxassetid://YOUR_ICON_ASSET_ID",
        ["settings"] = "rbxassetid://YOUR_ICON_ASSET_ID",
    },
})

local Overview = Window:CreateTab({
    Name = "Overview",
    Icon = "layout-dashboard",
})

local General = Overview:CreateSection("General")
General:CreateParagraph({
    Title = "Welcome to Uranium",
    Content = "A clean, premium interface for your Roblox scripts.",
})

General:CreateButton({
    Name = "Example action",
    Callback = function()
        print("Hello from Uranium")
    end,
})

General:CreateToggle({
    Name = "Enable feature",
    Default = false,
    Callback = function(enabled)
        print("Enabled:", enabled)
    end,
})

General:CreateSlider({
    Name = "Walk speed",
    Min = 16,
    Max = 100,
    Default = 16,
    Step = 1,
    Callback = function(value)
        print("Walk speed:", value)
    end,
})

General:CreateInput({
    Name = "Player name",
    Placeholder = "Enter a username...",
    Callback = function(value, enterPressed)
        print(value, enterPressed)
    end,
})

local Settings = Window:CreateTab({
    Name = "Settings",
    Icon = "settings",
})

local Preferences = Settings:CreateSection("Preferences")
Preferences:CreateLabel("Settings can be grouped into sections.")
Preferences:CreateDivider()
```

## API

### Window
- `Uranium:CreateWindow(options)`
- `Window:CreateTab(options)`
- `Window:SelectTab(tabOrName)`
- `Window:Destroy()`

### Tab
- `Tab:CreateSection(title)`

### Section
- `Section:CreateLabel(optionsOrText)`
- `Section:CreateParagraph({ Title, Content })`
- `Section:CreateButton({ Name, Callback })`
- `Section:CreateToggle({ Name, Default, Callback })` returns `Set(value)` and `Get()`
- `Section:CreateSlider({ Name, Min, Max, Default, Step, Callback })` returns `Set(value)` and `Get()`
- `Section:CreateInput({ Name, Default, Placeholder, Callback })`
- `Section:CreateDivider()`

### Design rules
- The left navigation rail is part of the fixed shell. Scripts create tabs, but cannot restyle or resize the rail.
- The top bar/search area is part of the fixed shell.
- The brand strip is the drag handle for moving the window.
- Main content is built from tabs and sections, with component values and accent theme configurable through the API.

## Lucide icons in Roblox

Lucide icons are SVGs. Roblox `ImageLabel` cannot render raw SVG markup directly. Upload the desired Lucide SVGs as image assets (PNG is suitable), then pass their asset IDs in `options.Icons`, keyed by Lucide's kebab-case icon names. The library deliberately does not invent asset IDs or silently download third-party icon files.

Example icon names: `layout-dashboard`, `chart-no-axes-combined`, `file-text`, `lightbulb`, `settings`, `plug`, `circle-help`.

## Notes
This is the initial 0.1.0 foundation, not a finished production release. Test in Roblox Studio and the target client environment. Executor-only APIs are optional and the library falls back to PlayerGui when `gethui` is unavailable.
