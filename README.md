<p align="center">
  <img src="https://github.com/nelsonbeiroa4-dotcom/Uranium-UI/blob/main/Uranium-Logo.png" width="96" alt="Uranium Logo" />
</p>

<h1 align="center">Uranium UI</h1>

<p align="center">
  Dark Bento-style UI library for Roblox scripts. Uranium keeps its original visual language: fixed draggable sidebar, global search, responsive Bento cards, dark surfaces and lime accents.
</p>

## Quick start

```lua
local repo = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/refs/heads/main/src/"
local Uranium = loadstring(game:HttpGet(repo .. "Uranium.lua"))()

local Window = Uranium:CreateWindow({
    Title = "Uranium",
    ToggleKey = Enum.KeyCode.RightControl,
    Debug = true,
    Responsive = true,
})

local Tab = Window:CreateTab({ Name = "Home", Title = "Dashboard", Icon = "layout-dashboard" })
local Section = Tab:AddSection({ Title = "Controls", Side = "Left" })

local Toggle = Section:AddToggle({
    Title = "Enabled",
    Default = false,
    Flag = "Enabled",
    Callback = function(value) print("Enabled:", value) end,
})

Toggle:OnChanged(function(value, previous)
    print("Changed from", previous, "to", value)
end)

local Slider = Section:AddSlider({
    Title = "Speed", Min = 0, Max = 100, Default = 25, Flag = "Speed",
})

local Text = Section:AddTextArea({
    Title = "Notes", Placeholder = "Write something...", MaxCharacters = 300,
    CharacterCounter = true, Flag = "Notes",
})

local Amount = Section:AddNumericInput({
    Title = "Amount", Min = 0, Max = 500, Step = 5, Default = 25, Flag = "Amount",
})

local Foldout = Section:AddCollapsible({ Title = "Advanced", DefaultExpanded = false })
Foldout:AddLabel("Additional information")
Foldout:AddButton({ Title = "Run action", Callback = function() print("Action") end })

local Dialog = Window:CreateDialog({
    Title = "Confirm",
    Description = "Do you want to continue?",
    OnConfirm = function() print("Confirmed") end,
    OnCancel = function() print("Cancelled") end,
})

-- Existing flags remain available.
Uranium.Flags.Speed:SetValue(50)
print(Uranium.StateManager:Get("Speed"))

-- Clean up the window and its tracked global connections.
Window:OnUnload(function() print("Window unloaded") end)
-- Window:Unload()
```

## Window configuration

| Option | Type | Default | Description |
|---|---|---|---|
| `Title` | string | `"Uranium"` | Window title |
| `Size` | UDim2 | `900 x 565` | Base window size |
| `ToggleKey` | Enum.KeyCode | RightControl | Visibility shortcut |
| `UnlockMouse` | boolean | true | Allow mouse use while open |
| `Debug` | boolean | false | Show additional callback error notifications |
| `Responsive` | boolean | true | Enable viewport scaling and compact columns |
| `ResponsiveMinScale` | number | 0.48 | Minimum UI scale |
| `ResponsiveMaxScale` | number | 1 | Maximum UI scale |
| `CompactBreakpoint` | number | 740 | Width at which Bento columns stack |
| `MobileToggle` | boolean | true | Floating toggle on touch devices |

## Categories, tabs and sections

```lua
local Category = Window:CreateCategory("Gameplay")
local Tab = Category:CreateTab({ Name = "Movement", Title = "Movement", Icon = "zap" })
local Section = Tab:AddSection({ Title = "Character", Side = "Left", Glow = false })

-- Shorthand:
local OtherTab = Window:CreateTab({ Name = "Settings", Category = "System" })
```

- `Window:CreateCategory(name)`
- `Category:CreateTab(config)`
- `Window:CreateTab(config)`
- `Tab:AddSection(config)`
- `Tab:AddStatRow()`

Sections support `Side = "Left"`, `"Right"`, or `"Full"`. When omitted, Uranium balances the two columns.

## Controls

| Method | Main options | Returns |
|---|---|---|
| `AddToggle` | Title, Description, Default, Keybind, CountAsModule, Flag, Callback | Toggle control |
| `AddSlider` | Title, Min, Max, Default, Rounding, Suffix, Flag, Callback | Slider control |
| `AddDropdown` | Title, Values, Default, Multi, Flag, Callback | Dropdown control |
| `AddSearchDropdown` | Title, Values, Default, Multi, MaxHeight, Flag, Callback | Search dropdown |
| `AddPlayerList` | Title, Flag and player-list options | Player-list control |
| `AddButton` | Title, Icon, Style, Callback | TextButton instance |
| `AddInput` | Title, Placeholder, Default, Numeric, Finished, Flag, Callback | Input control |
| `AddTextArea` | Title, Description, Placeholder, Default, MaxCharacters, CharacterCounter, Finished, Flag, Callback | TextArea control |
| `AddNumericInput` | Title, Min, Max, Default, Step, Decimals, Suffix, Flag, Callback | Numeric input |
| `AddKeybind` | Title, Default, Mode, Flag, Callback, ChangedCallback | Keybind control |
| `AddColorPicker` | Title, Default, Flag, Callback | Color picker |
| `AddProgress` | Title, Value, Max, Suffix, Color | Progress control |
| `AddImage` | Title, Image, Size/Height, AspectRatio, CornerRadius, Callback, Tooltip | Image control |
| `AddCollapsible` | Title, DefaultExpanded, Tooltip | Collapsible container |
| `AddParagraph` | Title, Content | Paragraph control |
| `AddLabel` | text | Label control |
| `AddDivider` | no options | Divider instance |

### Component lifecycle

Table-backed controls registered through sections expose common lifecycle methods:

```lua
Control:SetVisible(false)
Control:GetVisible()
Control:SetDisabled(true)
Control:GetDisabled()
Control:SetTitle("Updated title")
Control:SetDescription("Updated description")
Control:SetTooltip("Context help")
Control:Destroy()
```

Tooltip options can be passed as a string or table: `Tooltip = { Text, Description, Position, Delay, Duration }`. Positions are `"Top"`, `"Bottom"`, `"Left"`, and `"Right"`. Tooltips are opt-in and do not alter the default control layout.

Controls with values expose `SetValue(value, silent)` and `GetValue()`. A control can subscribe to changes:

```lua
local connection = Control:OnChanged(function(value, previous)
    print(value, previous)
end)

connection:Disconnect()
Control:OnDestroy(function() print("Control destroyed") end)
```

The existing `AddButton` returns its Roblox TextButton instance; it is not a table-backed control and therefore does not expose the common lifecycle wrapper.

### Collapsible content

```lua
local Foldout = Section:AddCollapsible({
    Title = "Advanced settings",
    DefaultExpanded = false,
})

Foldout:AddLabel("Extra information")
Foldout:AddButton({ Title = "Execute", Callback = function() print("Executed") end })
Foldout:SetExpanded(true)
```

### Dialogs

```lua
local dialog = Window:CreateDialog({
    Title = "Delete configuration?",
    Description = "This action cannot be undone.",
    Buttons = {
        { Title = "Delete", Primary = true, Callback = function() print("Deleted") end },
        { Title = "Cancel", Callback = function() print("Cancelled") end },
    },
    OnClose = function(action) print("Closed:", action) end,
})

dialog:SetTitle("Confirm deletion")
dialog:SetDescription("Please confirm this action.")
-- dialog:Close("programmatic")
```

`Window:ShowDialog(config)` is an alias for `Window:CreateDialog(config)`. A dialog can receive a `Content` callback: `Content = function(contentFrame, dialog) ... end`.

## State and events

Every flagged control is registered with both `Uranium.Flags` and `Uranium.StateManager`.

```lua
Uranium.StateManager:Set("Speed", 42)
local speed = Uranium.StateManager:Get("Speed")
local allValues = Uranium.StateManager:GetAll()

local stateConnection = Uranium:On("StateChanged", function(flag, value, previous, source)
    print(flag, value, previous)
end)
stateConnection:Disconnect()
```

Supported global events include `StateChanged` and `ThemeChanged`. Window events include `TabChanged`, `Opened`, `Closed`, `Unload`, `ControlChanged`, `DialogOpened`, and `ActiveModulesChanged`.

```lua
local tabConnection = Window:On("TabChanged", function(newTab, previousTab) end)
local unloadConnection = Window:OnUnload(function() end)
```

Module listeners can be disconnected:

```lua
local moduleConnection = Window:OnActiveModulesChanged(function(count, total, names) end)
moduleConnection:Disconnect()
```

## Themes

Existing color theme keys remain supported. Custom theme groups can also be stored:

```lua
Uranium:ApplyTheme({
    Accent = Color3.fromRGB(163, 230, 53),
    WindowBg = Color3.fromRGB(13, 15, 13),
    TextSizes = { Default = 12 },
    CornerRadii = { Default = 10 },
    Transparency = { Background = 0.1, Image = 0 },
    Animations = { Enabled = true, Speed = 1 },
    Custom = { Font = Enum.Font.Gotham, ShadowTransparency = 0.55 },
})

local customTheme = Uranium:CreateTheme({
    Accent = Color3.fromRGB(120, 220, 80),
})
```

The `Default` text size and corner radius values, `Transparency.Background` / `Transparency.Image`, `Custom.Font`, `Custom.ShadowImage` / `Custom.ShadowTransparency`, and animation settings are applied to existing UI instances. Other keys are retained as metadata for addons and custom components.

`Uranium:OnThemeChanged(callback)` subscribes to theme updates. Existing ThemeManager compatibility is retained.

## Stats and notifications

```lua
local Stats = Tab:AddStatRow()
local PlayersStat = Stats:AddStat({ Title = "Players", Value = "0", Icon = "users" })
PlayersStat:SetValue("12")
PlayersStat:SetSubtext("In this server")
PlayersStat:SetBadge("Live", "Accent")
PlayersStat:SetIcon("users")
PlayersStat:SetGlow(true)

Uranium:Notify({ Title = "Saved", Content = "Configuration saved.", Type = "Success", Duration = 3 })
```

## Addons

The existing addons remain in `src/`:

- `ThemeManager.lua` — theme presets and theme controls.
- `SaveManager.lua` — configuration save/load/autoload.
- `Watermark.lua` — draggable FPS and ping display.
- `KeybindList.lua` — active module HUD.

Use the existing addon setup instructions in their source files and the previous examples. The core retains `Uranium.Flags` to preserve compatibility with existing scripts and SaveManager.

## Project structure

```text
src/
├── Uranium.lua
├── ThemeManager.lua
├── SaveManager.lua
├── Watermark.lua
└── KeybindList.lua
examples/
└── Example.lua
```

## Compatibility and limitations

- Existing method names and the original Dark Bento layout are retained.
- The current core remains a single distributable `Uranium.lua`; the addon files remain separate.
- `SetTooltip` creates a contextual tooltip for table-backed controls.
- Responsive scaling and compact-column behavior were already present; the new options make them configurable.
- Theme metadata groups are stored and emitted through theme events; arbitrary custom metadata does not automatically restyle every existing instance.
- This repository change has not been executed inside Roblox in this environment. Validate UI behavior, executor-specific APIs, and addon interactions in a real Roblox client before publishing a release.
