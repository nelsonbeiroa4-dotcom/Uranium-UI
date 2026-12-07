<p align="center">
  <img src="https://github.com/nelsonbeiroa4-dotcom/Uranium-UI/blob/main/Uranium-Logo.png" width="96" alt="Uranium Logo" />
</p>

<h1 align="center">Uranium UI</h1>

<p align="center">
  Dark Bento-style UI library for Roblox scripts. Uranium keeps its original visual language: fixed draggable sidebar, global search, responsive Bento cards, dark surfaces and lime accents.
</p>

## Quick start

```lua
local repo = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/"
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
| `Position` | UDim2 | Center | Initial window position |
| `ToggleKey` | Enum.KeyCode | RightControl | Visibility shortcut |
| `AlwaysOnTop` | boolean | false | Place the ScreenGui above regular UI layers |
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

A fresh `Window` contains the window shell only: it does not create a dashboard, tabs, sections, or controls. Scripts explicitly build every tab and component they need.

Window layout can be controlled after creation:

```lua
Window:SetTitle("My script")
Window:SetToggleKey(Enum.KeyCode.RightAlt)
Window:SetSize(UDim2.fromOffset(860, 540))
Window:SetPosition(UDim2.fromScale(0.5, 0.5))
Window:SetSidebarWidth(232)
Window:SetSidebarCollapsed(true) -- same as SetCompact(true)
Window:SetAlwaysOnTop(true)
```

Tabs expose `SetTitle`, `SetIcon`, `SetOrder`, `GetOrder`, `SetVisible` and `Destroy`.

## Controls

| Method | Main options | Returns |
|---|---|---|
| `AddToggle` / `AddCheckbox` | Title, Description, Default, Keybind, CountAsModule, Flag, Callback | Boolean control |
| `AddSlider` | Title, Min, Max, Default, Rounding, Prefix, Suffix, FormatDisplayValue, AllowRightClickInput, Flag, Callback | Slider control |
| `AddDropdown` | Title, Values, Default, Multi, Searchable, DisabledValues, ValueImages, FormatDisplayValue, Flag, Callback | Dropdown or search dropdown |
| `AddKeyBox` | Title, Default, MaxLength, Validation, VerifyValue, Flag, Callback | Validated key/text entry |
| `AddColorPicker` | Title, Default, Transparency, AllowTransparency, Flag, Callback | HSV picker with optional transparency |
| `AddBadge` | Text, Variant, Color, Tooltip | Small status badge |
| `AddEmptyState` | Title, Description, Icon | Empty-content placeholder |
| `AddBlank` / `AddSpacer` | Height | Adjustable layout spacing |
| `AddSearchDropdown` / `AddSearchableDropdown` | Title, Values, Default, Multi, MaxHeight, DisabledValues, ValueImages, FormatDisplayValue, Flag, Callback | Search dropdown |
| `AddPlayerList` | Title, Flag and player-list options | Player-list control |
| `AddButton` | Title, Icon, Style, Callback | TextButton instance |
| `AddInput` | Title, Placeholder, Default, Numeric, Finished, Flag, Callback | Input control |
| `AddTextArea` | Title, Description, Placeholder, Default, MaxCharacters, CharacterCounter, Finished, Flag, Callback | TextArea control |
| `AddNumericInput` | Title, Min, Max, Default, Step, Decimals, Suffix, Flag, Callback | Numeric input |
| `AddStepper` | Same as AddNumericInput | Numeric input alias |
| `AddRadioGroup` | Title, Options/Values, Default, Layout, Flag, Callback | Single-choice options |
| `AddSegmentedControl` | Title, Options/Values, Default, Flag, Callback | Compact option selector |
| `AddSearchBox` | Title, Placeholder, Default, Validation, Flag, Callback | Validated search/input |
| `AddGroupbox` | Title, Tooltip | Nested script controls |
| `AddTabbox` | Title | Tabbed groupbox |
| `AddDataTable` | Title, Columns, Data, Searchable, Sortable, Height, Callback | Searchable data rows |
| `AddTreeView` | Title, Nodes, Height, Flag, Callback | Hierarchical options |
| `AddLog` | Title, Height, MaxEntries, AutoScroll, OnEntry | Script text log |
| `AddRichText` | Title, Content, RichText | Formatted script information |
| `AddCustom` | Registered component name, config | Custom registered component |
| `AddKeybind` | Title, Default, Mode, Flag, Callback, ChangedCallback | Keybind control (`Toggle`, `Hold`, `Always`, `Press`) |
| `AddKeyPicker` | Same as AddKeybind | Keybind alias |
| `AddColorPicker` | Title, Default, Flag, Callback | Color picker |
| `AddProgress` | Title, Value, Max, Suffix, Color | Progress control |
| `AddImage` | Title, Image, Size/Height, AspectRatio, CornerRadius, Callback, Tooltip | Image control |
| `AddCollapsible` | Title, DefaultExpanded, Tooltip | Collapsible container |
| `AddContainer` | Title, Description, Layout, Columns, Gap, Padding, Style, Dependency | Composable layout container |
| `AddCard` | Title, Description, Icon, Gap | Card-style container |
| `AddRow` | Gap | Horizontal container |
| `AddGrid` | Columns, Gap, CellHeight | Grid container |
| `AddStack` | Gap | Vertical container |
| `AddDependencyBox` / `AddDependencyGroupbox` | Dependency, DependencyOptions | Conditional container |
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

Tooltip options can be passed as a string or table: `Tooltip = { Text, Description, Position, Delay, Duration }`. Positions are `"Top"`, `"Bottom"`, `"Left"`, and `"Right"`. Tooltips are opt-in and do not alter the default control layout. Uranium automatically flips the tooltip to the opposite side when the requested side has no room and clamps it inside the main window. Set `FollowCursor = true` (or `Position = "Cursor"`) to show the tooltip next to the mouse pointer. Hover entry/exit is detected by the target control; while active, the tooltip follows the pointer every rendered frame and flips above/left near window edges.

Controls with values expose `SetValue(value, silent)` and `GetValue()`. A control can subscribe to changes:

```lua
local connection = Control:OnChanged(function(value, previous)
    print(value, previous)
end)

connection:Disconnect()
Control:OnDestroy(function() print("Control destroyed") end)
```

The existing `AddButton` returns its Roblox TextButton instance; it is not a table-backed control and therefore does not expose the common lifecycle wrapper. Set `DoubleClick = true` to require a double-click; `DoubleClickTime` controls the click interval.

All table-backed controls accept common `Visible` and `Disabled` initial options in addition to `SetVisible` and `SetDisabled`. Inputs accept `MaxLength`, `AllowEmpty`, `ClearTextOnFocus` and a custom `VerifyValue(value)` validator. Sliders expose `SetMin`, `SetMax`, `SetSuffix` and `SetPrefix`. Set `AllowRightClickInput = true` to let users right-click the value and enter an exact number. Color pickers expose `SetTransparency`, `GetTransparency` and `SetValueRGB(color, transparency, silent)`; the opacity track is shown only when `Transparency` or `AllowTransparency = true` is requested. Dropdowns expose `AddValues`, `SetDisabledValues`, `AddDisabledValues`, `GetActiveValues`, `SetValueImages`, `AddValueImages` and `GetValueImage`. Both standard and searchable dropdowns accept arrays, maps such as `Values = { safe = "Safe mode" }`, or option records such as `{ Value = "safe", Label = "Safe mode" }`. `FormatDisplayValue(value, option)` can customize labels, while `ValueImages = { safe = "rbxassetid://..." }` adds optional per-value icons.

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
Dialog panels automatically adapt their width and height to the title, description, and button labels. Short confirmations stay compact, while longer descriptions wrap and expand the panel without crowding the action buttons. Only one active dialog is allowed across the entire Uranium runtime, even when multiple windows are created; opening another replaces the previous one immediately, so dialogs never stack.


## Dependencies between controls

A control can be shown/hidden or disabled based on a Flag, another control, or a predicate:

```lua
local Master = Section:AddToggle({
    Title = "Enable advanced options",
    Flag = "AdvancedEnabled",
})

local Dependent = Section:AddSlider({
    Title = "Advanced amount",
    Min = 0, Max = 100, Default = 25,
    Dependency = { Flag = "AdvancedEnabled", Value = true },
    DependencyOptions = { Mode = "Disable" },
})

-- Shorthand: treat a Flag as true when no expected Value is supplied.
local AnotherControl = Section:AddInput({
    Title = "Only when enabled",
    Dependency = "AdvancedEnabled",
})
```

Dependency modes:
- Default: hide the control until the dependency is satisfied.
- `DependencyOptions = { Mode = "Disable" }`: keep it visible but disable interaction.

A predicate can also be supplied: `Dependency = function(states, control) return states.AdvancedEnabled == true end`.

## Groups and nested controls

```lua
local Group = Section:AddGroupbox({ Title = "Reconnect" })
Group:AddToggle({ Title = "Auto reconnect", Flag = "AutoReconnect" })
Group:AddInput({ Title = "Delay", Default = "5", Flag = "ReconnectDelay" })
Group:AddDropdown({
    Title = "Strategy",
    Values = { "Fast", "Balanced", "Safe" },
    Default = "Balanced",
    Flag = "ReconnectStrategy",
})

local Tabs = Section:AddTabbox({ Title = "Profiles" })
local General = Tabs:AddTab("General")
General:AddToggle({ Title = "Profile A", Flag = "ProfileA" })
local Advanced = Tabs:AddTab("Advanced")
Advanced:AddInput({ Title = "Identifier", Flag = "Identifier" })
```

Groupbox and Tabbox are intended for organizing script options. They retain the same control callbacks, Flags, lifecycle methods, dependencies and tooltips.

## Composable layout containers

Containers are building blocks, not pre-populated panels. Create only the layout you need; every container can host the same control builders as a normal section, and containers can be nested.

```lua
local Tab = Window:CreateTab({ Name = "Movement", Icon = "move" })
local Section = Tab:AddSection({ Title = "Movement", Side = "Full" })

local Card = Section:AddCard({
    Title = "Character",
    Description = "Movement options",
    Icon = "user",
    Gap = 8,
})

Card:AddToggle({ Title = "Enabled", Flag = "MovementEnabled" })
Card:AddSlider({ Title = "Speed", Min = 0, Max = 100, Default = 16 })

local Row = Section:AddRow({ Gap = 8 })
Row:AddButton({ Title = "Reset", Callback = function() end })
Row:AddBadge({ Text = "Ready", Variant = "Success" })

local Grid = Section:AddGrid({ Columns = 2, Gap = 10, CellHeight = 56 })
Grid:AddToggle({ Title = "Option A" })
Grid:AddDropdown({ Title = "Mode", Values = { "Safe", "Fast" } })

local Advanced = Card:AddCollapsible({ Title = "Advanced", DefaultExpanded = false })
Advanced:AddInput({ Title = "Custom value", MaxLength = 24 })
```

Supported layouts:

- `AddContainer({ Layout = "Vertical" | "Horizontal" | "Grid" })`
- `AddCard`, `AddStack`, `AddRow` and `AddGrid` are convenience builders.
- `AddDependencyBox` and `AddDependencyGroupbox` are containers that accept the standard `Dependency` and `DependencyOptions` configuration.
- Containers expose `SetColumns` and `SetSpacing` where applicable, plus the same lifecycle methods as other table-backed components.
- Nested controls keep their normal Flags, state synchronization, callbacks, dependencies, tooltips, events, and cleanup. Destroying a container also destroys its child controls and unregisters their flags.

`AddCheckbox` is an alias of `AddToggle` and intentionally retains Toggle serialization. `AddBlank({ Height = 16 })` and `AddSpacer(16)` add adjustable vertical space. All these blocks are opt-in; no container or control is inserted automatically.

## Data controls for scripts

```lua
local Table = Section:AddDataTable({
    Title = "Targets",
    Columns = {
        { Title = "Name", Key = "Name", Width = 0.6 },
        { Title = "User ID", Key = "UserId", Width = 0.4 },
    },
    Data = {
        { Name = "PlayerOne", UserId = 123 },
        { Name = "PlayerTwo", UserId = 456 },
    },
    Searchable = true,
    Sortable = true,
    Callback = function(row) print(row.Name) end,
})

Table:SetData({ { Name = "NewTarget", UserId = 789 } })
Table:SetSort("UserId", false)

local Tree = Section:AddTreeView({
    Title = "Options",
    Nodes = {
        {
            Id = "movement",
            Title = "Movement",
            Children = {
                { Id = "speed", Title = "Speed", Value = "speed" },
                { Id = "jump", Title = "Jump", Value = "jump" },
            },
        },
    },
    Callback = function(node) print(node.Title) end,
})
Tree:ExpandAll()
Tree:SetValue("speed")

local Log = Section:AddLog({ Title = "Script log", MaxEntries = 100 })
Log:Append("Connected to server", "Success")
Log:Append("Retrying request", "Warning")
local entries = Log:GetEntries()
```

These components are intended for managing script-owned data, options, targets and text output. Uranium does not add charting, 3D scene viewers or game-world visualizers as part of this toolkit.

## Commands and context menus

The command palette opens with **Ctrl + K**. It includes built-in navigation and module actions plus commands registered by the script.

```lua
local command = Window:RegisterCommand({
    Name = "Print active modules",
    Description = "Show active script modules",
    Category = "Developer",
    Keywords = "debug modules",
    Callback = function()
        local count, total, names = Window:GetActiveModules()
        print(count, total, table.concat(names, ", "))
    end,
})

-- Open it from a button or another action:
Window:OpenCommandPalette()
Window:ExecuteCommand("Print active modules")

-- Remove the custom command when it is no longer needed:
command:Destroy()
```

Components can define a right-click context menu:

```lua
Section:AddToggle({
    Title = "Auto reconnect",
    Flag = "AutoReconnect",
    ContextMenu = {
        { Title = "Enable", Callback = function() Uranium.Flags.AutoReconnect:SetValue(true) end },
        { Title = "Disable", Style = "Danger", Callback = function() Uranium.Flags.AutoReconnect:SetValue(false) end },
    },
})
```

You can also open a menu directly with `Window:ShowContextMenu(items, position)`.

## Custom components and local plugins

Register a component factory once and add instances to any section:

```lua
Uranium:RegisterComponent("ScriptAction", function(context, config)
    local button = context.Create("TextButton", {
        Parent = context.Parent,
        Size = UDim2.new(1, 0, 0, 32),
        Text = config.Title or "Run action",
    })
    local control = { Type = "CustomAction", Value = false }
    function control:SetValue(value) self.Value = value == true end
    function control:GetValue() return self.Value end
    return { Frame = button, Control = control, SearchText = config.Title }
end)

local Custom = Section:AddCustom("ScriptAction", { Title = "Custom action" })
```

Plugins are local Lua tables; Uranium does not automatically download or execute arbitrary plugin code. Plugins can register custom component types and subscribe to Uranium events:

```lua
Window:LoadPlugin("MyPlugin", {
    Init = function(library, context)
        local connection = context.On("CommandRegistered", function(command)
            print("Registered:", command.Name)
        end)
        return function()
            connection:Disconnect()
        end
    end,
})
```

A plugin can be unloaded with `Window:UnloadPlugin(name)`. Window unload runs plugin cleanup callbacks and disconnects the plugin's registered event connections.

## Validation, localization and diagnostics

```lua
local Input = Section:AddInput({
    Title = "Server code",
    Validation = {
        Required = true,
        MinLength = 3,
        MaxLength = 12,
        Pattern = "^[%w_]+$",
        PatternMessage = "Use letters, numbers and underscores only",
    },
    OnValidationFailed = function(value, reason) warn(reason) end,
})

local ok, normalized = Uranium.Validation.Number("25", 0, 100)

Uranium:RegisterLocale("en", { connected = "Connected" })
Uranium:RegisterLocale("es", { connected = "Conectado" })
Uranium:SetLocale("es")
print(Uranium:T("connected"))

local diagnostics = Uranium:GetDiagnostics(Window)
local performance = Uranium:GetPerformanceStats()
print(diagnostics.Components, diagnostics.Connections, performance.CallbackErrors)
```

Validation helpers include `Required`, `Number`, `Length`, `OneOf` and `Validate`. `GetPerformanceStats()` reports callback counts, errors and execution time; it does not draw graphs or overlays.

## Notifications

```lua
local notification = Uranium:Notify({
    Title = "Configuration ready",
    Content = "Choose an action.",
    Persistent = true,
    Actions = {
        { Title = "Continue", Primary = true, Callback = function(handle) handle:Dismiss() end },
        { Title = "Later", Callback = function() print("Deferred") end },
    },
})

notification:Update("Configuration loaded")
notification:SetProgress(0.75)
notification:Dismiss()

local history = Uranium:GetNotificationHistory()
Uranium:DismissAllNotifications()
```

## SaveManager history and autosave

```lua
-- Save() automatically snapshots an existing profile before overwriting it.
SaveManager:SetHistoryLimit(20) -- Keep at most 20 snapshots per profile.
SaveManager:Save("main")

local versions = SaveManager:GetHistory("main")
if versions[1] then
    -- RestoreHistory also preserves the currently saved file as a snapshot.
    SaveManager:RestoreHistory("main", versions[1])
end

local ok, diff = SaveManager:CompareConfigs("main", "backup")
if ok then
    print("Added:", #diff.Added, "Changed:", #diff.Changed, "Removed:", #diff.Removed)
end

-- Autosave is opt-in. The handle can be stopped manually and is stopped on Window unload.
local autosave = SaveManager:StartAutosave(120, "main", Window)
-- autosave:Stop()
```

Configs are versioned. `RegisterMigration(version, callback)` lets a script register additional migrations; built-in migrations normalize older payloads to the current SaveManager schema.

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

The ThemeManager now exposes these settings as controls in its optional Theme Studio section: global text size, corner radius, background transparency, animation enable/speed and interface font. Importing or applying a saved theme also updates those controls so the editor does not drift out of sync.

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
├── Example.lua
tests/
└── ScriptToolkitSmokeTest.lua
```

## Compatibility and limitations

- Existing method names and the original Dark Bento layout are retained.
- The current core remains a single distributable `Uranium.lua`; the addon files remain separate.
- Stepper and KeyPicker are convenience aliases for NumericInput and Keybind.
- Groupbox/Tabbox, command palette, contexts and data controls are designed for script options, actions and script-managed records.
- SaveManager v3 adds built-in config migrations, capped version snapshots (20 by default), profile comparison and opt-in autosave.
- Advanced plugins are registered as local tables and are unloaded with their connections; no plugin source is automatically fetched by the plugin manager.
- `SetTooltip` creates a contextual tooltip for table-backed controls.
- Responsive scaling and compact-column behavior were already present; the new options make them configurable.
- Theme metadata groups are stored and emitted through theme events; arbitrary custom metadata does not automatically restyle every existing instance.
- This repository change has not been executed inside Roblox in this environment. Validate UI behavior, executor-specific APIs, and addon interactions in a real Roblox client before publishing a release.
