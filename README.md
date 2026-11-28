# Uranium UI

Premium dark UI library for Roblox scripts, designed to be loaded from script executors such as Potassium, Solara and Xeno (provided the executor supports the required Luau APIs).

This is **not a Roblox Studio ModuleScript workflow**. The intended entry point is `loadstring(game:HttpGet(rawUrl))()`.

## Executor quick start

Paste this into your executor:

```lua
local Uranium = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/Uranium.lua"
))()

local Window = Uranium:CreateWindow({
    Brand = "Uranium",
    BrandSubtitle = "SCRIPT INTERFACE",
    Title = "Dashboard",
    Size = UDim2.fromOffset(940, 590),
    Accent = Color3.fromRGB(177, 255, 67),
})

local Overview = Window:CreateTab({ Name = "Overview", Icon = "layout-dashboard" })
local Main = Overview:CreateSection("Main")

Main:CreateParagraph({
    Title = "Welcome back",
    Content = "Uranium UI loaded successfully.",
})

Main:CreateButton({
    Name = "Test button",
    Callback = function()
        print("Uranium is working")
    end,
})

Main:CreateToggle({
    Name = "Enable feature",
    Default = false,
    Callback = function(enabled)
        print("Enabled:", enabled)
    end,
})

Main:CreateSlider({
    Name = "Walk speed",
    Min = 16,
    Max = 100,
    Default = 16,
    Step = 1,
    Callback = function(value)
        print("Value:", value)
    end,
})

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
local Preferences = Settings:CreateSection("Preferences")
Preferences:CreateInput({
    Name = "Player name",
    Placeholder = "Enter a username...",
    Callback = function(value)
        print(value)
    end,
})
```

Run the full dashboard preview from [examples/Basic.lua](examples/Basic.lua). It creates a three-card metric row, two visual dashboard panels, and separate Player and Settings tabs. The old one-button snippet is only an outdated minimal test; replace it with the current example to see the Player and Settings tabs plus the extra controls.

## API

### Window
- `Uranium:CreateWindow(options)`
- `Window:CreateTab({ Name, Icon, Selected })`
- `Window:SelectTab(tabOrName)`
- `Window:Destroy()`

### Tab
- `Tab:CreateSection(title)` — full-width settings/control section.
- `Tab:CreateGrid({ Columns, CellHeight, Gap })` — dashboard card grid.

### Grid
- `Grid:CreateMetricCard({ Title, Value, Trend, Description, Icon })`
- `Grid:CreateCard({ Title, Icon, Value, Description, Build })` — use `Build(card, theme)` to draw custom Roblox UI inside the card.

The library includes a built-in Lucide Roblox asset catalog for common names such as `layout-dashboard`, `settings`, `user-round`, `chart-line`, `activity`, `search`, and `x`. Custom images can still override the built-in catalog through `options.Icons`.

### Section
- `Section:CreateLabel(optionsOrText)`
- `Section:CreateParagraph({ Title, Content })`
- `Section:CreateButton({ Name, Callback })`
- `Section:CreateToggle({ Name, Default, Callback })` returns `Set(value)` and `Get()`
- `Section:CreateSlider({ Name, Min, Max, Default, Step, Callback })` returns `Set(value)` and `Get()`
- `Section:CreateInput({ Name, Default, Placeholder, Callback })`
- `Section:CreateDivider()`

## Executor compatibility

The library attempts to parent its ScreenGui to `gethui()` when that function exists, then falls back to CoreGui and finally LocalPlayer.PlayerGui. Executor environments differ; this fallback does not guarantee every executor supports every API. The library does not use a Studio-only `require(path.to.Module)` workflow.

## Lucide icons

Lucide icons are SVGs; Roblox ImageLabels cannot render raw SVG markup. Upload or otherwise provide the chosen Lucide icons as Roblox image assets and map kebab-case names to asset IDs with the `Icons` option. Example: `Icons = { ["layout-dashboard"] = "rbxassetid://123456" }`. If no asset is provided, a small neutral fallback glyph is shown.

## Design constraints

- The left navigation rail is fixed; scripts add tabs but cannot restyle or resize it.
- The top bar/search area is fixed.
- The small brand strip is the drag handle.
- Main content is created through tabs, sections and controls.
- Theme colors and accent can be customized through `CreateWindow`.

## Current status

Early development build (0.1.0). It is a UI foundation, not a fully tested release. Compatibility should be tested separately in each executor.
