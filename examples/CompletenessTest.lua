--[[
    Uranium UI - Interactive Completeness Test
    Target: feature/library-completeness
    Pinned core revision: 970a3086f6b435e14a788980fb0a87f3a2ccbec9

    This is an interactive visual/API test. It does not modify game mechanics.
    Use the buttons in the "Core API" tab to run the grouped checks.
    Right Control toggles the window.
]]

local SOURCE_COMMIT = "970a3086f6b435e14a788980fb0a87f3a2ccbec9"
local SOURCE_BASE = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/" .. SOURCE_COMMIT .. "/src/"

local function loadModule(fileName)
    local source = game:HttpGet(SOURCE_BASE .. fileName)
    local chunk, compileError = loadstring(source)
    assert(chunk, compileError or ("Could not compile " .. fileName))
    return chunk()
end

local function loadOptional(fileName)
    local ok, result = pcall(loadModule, fileName)
    if not ok then
        warn("[Uranium QA] Optional module failed: " .. fileName .. " | " .. tostring(result))
        return nil
    end
    return result
end

local Uranium = loadModule("Uranium.lua")
local Window

local ok, failure = xpcall(function()
    Window = Uranium:CreateWindow({
        Title = "Uranium | Completeness QA",
        Size = UDim2.fromOffset(960, 640),
        Position = UDim2.fromScale(0.5, 0.5),
        ToggleKey = Enum.KeyCode.RightControl,
        Responsive = true,
        AlwaysOnTop = false,
        Debug = true,
    })

    local LayoutTab = Window:CreateTab({ Name = "Layout", Title = "Layout", Icon = "layout-dashboard" })
    local ControlsTab = Window:CreateTab({ Name = "Controls", Title = "Controls", Icon = "sliders-horizontal" })
    local DataTab = Window:CreateTab({ Name = "Data", Title = "Data", Icon = "database" })
    local CoreTab = Window:CreateTab({ Name = "Core API", Title = "Core API", Icon = "code-2" })
    local AddonsTab = Window:CreateTab({ Name = "Addons", Title = "Addons", Icon = "blocks" })

    -- ========================================================================
    -- SHARED QA LOG / HELPERS
    -- ========================================================================

    local LogSection = CoreTab:AddSection({
        Title = "Test results",
        Subtitle = "Run the checks below and watch the results here",
        Side = "Full",
    })

    local ResultsLog = LogSection:AddLog({
        Title = "Uranium QA Console",
        Height = 190,
        MaxEntries = 120,
        DefaultText = "Ready. Explore the tabs, then run the checks.",
    })

    local passCount, failCount = 0, 0

    local function log(message, level)
        ResultsLog:Append(tostring(message), level or "Info")
        print("[Uranium QA] " .. tostring(message))
    end

    local function check(name, callback)
        local passed, result = pcall(callback)
        if passed then
            passCount += 1
            log("PASS  " .. name, "Success")
            return true
        end

        failCount += 1
        log("FAIL  " .. name .. " | " .. tostring(result), "Error")
        warn("[Uranium QA] " .. name .. ": " .. tostring(result))
        return false
    end

    local function report()
        local summary = string.format("%d passed | %d failed", passCount, failCount)
        log("------------------------------------------------", "Info")
        log("QA SUMMARY: " .. summary, failCount == 0 and "Success" or "Warning")
        Uranium:Notify({
            Title = failCount == 0 and "Uranium QA passed" or "Uranium QA finished",
            Content = summary .. ". See the QA Console for details.",
            Type = failCount == 0 and "Success" or "Warning",
            Duration = 5,
        })
    end

    -- ========================================================================
    -- LAYOUT TAB: CONTAINERS, NESTING, VISIBILITY AND DISABLED STATE
    -- ========================================================================

    local LayoutSection = LayoutTab:AddSection({
        Title = "Composable layouts",
        Subtitle = "Card, row, grid, stack and nested controls",
        Side = "Full",
    })

    local MovementCard = LayoutSection:AddCard({
        Title = "Movement settings",
        Description = "A card containing regular controls",
        Icon = "move",
        Gap = 8,
    })

    local MovementEnabled = MovementCard:AddCheckbox({
        Title = "Enable movement",
        Default = true,
        Flag = "QA_MovementEnabled",
    })

    local MovementAmount = MovementCard:AddSlider({
        Title = "Movement amount",
        Min = 0,
        Max = 100,
        Default = 35,
        Prefix = "~",
        Suffix = " units",
        FormatDisplayValue = function(_, value)
            return tostring(value) .. "u"
        end,
        Flag = "QA_MovementAmount",
    })

    LayoutSection:AddToggle({
        Title = "Disable the movement card",
        Description = "Try changing this while interacting with the card above",
        Default = false,
        Callback = function(state)
            MovementCard:SetDisabled(state)
        end,
    })

    local VisibilityCard = LayoutSection:AddCard({
        Title = "Visibility test",
        Description = "The button below hides or reveals this control",
        Icon = "eye",
    })

    local VisibilityTarget = VisibilityCard:AddToggle({
        Title = "Visibility target",
        Default = true,
    })

    LayoutSection:AddButton({
        Title = "Toggle visibility target",
        Icon = "eye",
        Callback = function()
            VisibilityTarget:SetVisible(not VisibilityTarget:GetVisible())
            log("Visibility target: " .. tostring(VisibilityTarget:GetVisible()))
        end,
    })

    local InitiallyHidden = LayoutSection:AddToggle({
        Title = "Initially hidden control",
        Visible = false,
        Default = true,
    })

    LayoutSection:AddButton({
        Title = "Reveal initially hidden control",
        Icon = "eye",
        Callback = function()
            InitiallyHidden:SetVisible(true)
        end,
    })

    local InlineRow = LayoutSection:AddRow({ Title = "Horizontal row", Gap = 8 })
    InlineRow:AddToggle({ Title = "First", Default = true })
    InlineRow:AddToggle({ Title = "Second", Default = false })
    InlineRow:AddBadge({ Text = "ROW", Variant = "Accent" })

    local Grid = LayoutSection:AddGrid({
        Title = "Grid layout",
        Columns = 3,
        Gap = 8,
        CellHeight = 42,
    })
    Grid:AddBadge({ Text = "One", Variant = "Success" })
    Grid:AddBadge({ Text = "Two", Variant = "Warning" })
    Grid:AddBadge({ Text = "Three", Variant = "Neutral" })
    local GridToggle = Grid:AddToggle({ Title = "Grid child", Default = true })
    Grid:SetColumns(2)
    Grid:SetSpacing(10)

    local Stack = LayoutSection:AddStack({ Title = "Vertical stack", Gap = 6 })
    Stack:AddLabel("Stack item one")
    Stack:AddButton({
        Title = "Nested button",
        Callback = function() log("Nested stack button clicked", "Success") end,
    })

    local DependencyMaster = LayoutSection:AddToggle({
        Title = "Show dependency containers",
        Description = "Controls the dependency boxes below",
        Default = false,
        Flag = "QA_ContainerMaster",
    })

    local DependencyBox = LayoutSection:AddDependencyBox({
        Title = "Dependency box",
        Description = "Appears when the master toggle is enabled",
        Dependency = { Flag = "QA_ContainerMaster", Value = true },
    })
    DependencyBox:AddToggle({ Title = "Dependency box child", Default = true })

    local DependencyGroupbox = LayoutSection:AddDependencyGroupbox({
        Title = "Dependency groupbox alias",
        Dependency = { Flag = "QA_ContainerMaster", Value = true },
    })
    DependencyGroupbox:AddLabel("This also follows the master toggle.")

    local DisabledCard = LayoutSection:AddCard({
        Title = "Disabled inheritance test",
        Description = "Its child should inherit the disabled state",
        Disabled = true,
    })
    local InheritedChild = DisabledCard:AddToggle({
        Title = "Inherited disabled child",
        Default = false,
    })

    LayoutSection:AddButton({
        Title = "Re-enable inheritance test",
        Callback = function() DisabledCard:SetDisabled(false) end,
    })
    LayoutSection:AddButton({
        Title = "Disable inheritance test again",
        Callback = function() DisabledCard:SetDisabled(true) end,
    })

    local Group = LayoutSection:AddGroupbox({ Title = "Groupbox composition" })
    Group:AddToggle({ Title = "Group toggle", Default = true })
    Group:AddInput({ Title = "Group input", Default = "Nested", MaxLength = 16 })

    local Tabbox = LayoutSection:AddTabbox({ Title = "Tabbox composition" })
    local GeneralPane = Tabbox:AddTab("General")
    GeneralPane:AddToggle({ Title = "General option", Default = true })
    local AdvancedPane = Tabbox:AddTab("Advanced")
    AdvancedPane:AddNumericInput({ Title = "Advanced amount", Min = 0, Max = 100, Default = 25 })
    AdvancedPane:Select()

    local Foldout = LayoutSection:AddCollapsible({
        Title = "Collapsible section",
        DefaultExpanded = false,
    })
    Foldout:AddLabel("Expand and collapse this section.")
    Foldout:AddButton({
        Title = "Collapsible action",
        Callback = function() log("Collapsible action clicked", "Success") end,
    })

    local Blank = LayoutSection:AddBlank({ Height = 12 })
    local SpacerAlias = LayoutSection:AddSpacer({ Height = 8 })
    LayoutSection:AddButton({
        Title = "Increase spacer height",
        Callback = function()
            Blank:SetHeight(26)
            log("Spacer height: " .. tostring(Blank:GetHeight()))
        end,
    })

    local EmptyState = LayoutSection:AddEmptyState({
        Title = "Empty-state preview",
        Description = "This is the placeholder shown when a script has no records to display.",
        Icon = "inbox",
    })

    -- ========================================================================
    -- CONTROLS TAB: INPUTS, SELECTORS, SLIDERS, KEYBINDS AND COLOR
    -- ========================================================================

    local InputSection = ControlsTab:AddSection({
        Title = "Inputs and selectors",
        Subtitle = "Editable controls with runtime methods",
        Side = "Left",
    })

    local LimitedInput = InputSection:AddInput({
        Title = "Limited input",
        Placeholder = "Maximum 12 characters",
        Default = "URANIUM-TOO-LONG",
        MaxLength = 12,
        AllowEmpty = false,
        Flag = "QA_LimitedInput",
    })

    local KeyBox = InputSection:AddKeyBox({
        Title = "Validated key",
        Default = "URANIUM",
        MaxLength = 12,
        Validation = { Required = true, MinLength = 4 },
        VerifyValue = function(value)
            return value == "URANIUM", "Enter URANIUM to pass validation"
        end,
        Flag = "QA_KeyBox",
        Callback = function()
            log("KeyBox validation accepted", "Success")
        end,
    })

    local TextArea = InputSection:AddTextArea({
        Title = "Multiline notes",
        Description = "Try typing and using the character counter",
        Placeholder = "Write a note...",
        Default = "Uranium interactive test",
        MaxCharacters = 180,
        CharacterCounter = true,
        Flag = "QA_Notes",
    })

    local Numeric = InputSection:AddNumericInput({
        Title = "Numeric input",
        Min = 0,
        Max = 500,
        Step = 5,
        Decimals = 0,
        Default = 25,
        Suffix = " units",
        Flag = "QA_Numeric",
    })

    local SearchBox = InputSection:AddSearchBox({
        Title = "Search box",
        Placeholder = "Type to test validation...",
        Default = "alpha",
        Validation = { Required = true, MinLength = 2 },
        Flag = "QA_SearchBox",
    })

    local Radio = InputSection:AddRadioGroup({
        Title = "Radio group",
        Options = {
            { Title = "Balanced", Value = "balanced" },
            { Title = "Performance", Value = "performance" },
            { Title = "Quality", Value = "quality" },
        },
        Default = "balanced",
        Flag = "QA_Radio",
    })

    local Segmented = InputSection:AddSegmentedControl({
        Title = "Segmented control",
        Values = { "Low", "Medium", "High" },
        Default = "Medium",
        Flag = "QA_Segmented",
    })

    local Dropdown = ControlsTab:AddSection({
        Title = "Dropdown and visual controls",
        Side = "Right",
    })

    local MappedDropdown = Dropdown:AddDropdown({
        Title = "Mapped dropdown",
        Values = {
            safe = "Safe mode",
            balanced = "Balanced mode",
            fast = "Fast mode",
        },
        Default = "safe",
        DisabledValues = { "fast" },
        ValueImages = { safe = "rbxassetid://123456" },
        FormatDisplayValue = function(value, option)
            return option and option.Label and (option.Label .. " [" .. tostring(value) .. "]") or tostring(value)
        end,
        Flag = "QA_MappedDropdown",
    })

    MappedDropdown:AddValues({ turbo = "Turbo mode" })
    MappedDropdown:AddValueImages({ turbo = "rbxassetid://654321" })
    MappedDropdown:SetValueImages({
        safe = "rbxassetid://123456",
        turbo = "rbxassetid://654321",
    })
    MappedDropdown:SetText("Mapped dropdown test")
    MappedDropdown:SetDisabledValues({ "fast" })

    local SearchDropdown = Dropdown:AddDropdown({
        Title = "Searchable multi-select",
        Searchable = true,
        Values = {
            one = "First option",
            two = "Second option",
            three = "Third option",
            four = "Fourth option",
        },
        Default = { "one" },
        Multi = true,
        DisabledValues = { "four" },
        ValueImages = { one = "rbxassetid://123456" },
        Flag = "QA_SearchDropdown",
    })

    local Slider = Dropdown:AddSlider({
        Title = "Editable slider",
        Min = 0,
        Max = 100,
        Default = 40,
        Prefix = "$",
        Suffix = " USD",
        AllowRightClickInput = true,
        FormatDisplayValue = function(_, value)
            return "$" .. tostring(value)
        end,
        Flag = "QA_EditableSlider",
    })

    local Color = Dropdown:AddColorPicker({
        Title = "Color with transparency",
        Default = Color3.fromRGB(110, 180, 90),
        Transparency = 0.25,
        AllowTransparency = true,
        Flag = "QA_Color",
    })

    local Keybind = Dropdown:AddKeybind({
        Title = "Keybind mode test",
        Default = false,
        Mode = "Toggle",
        Flag = "QA_Keybind",
    })

    Dropdown:AddButton({
        Title = "Cycle keybind modes",
        Icon = "keyboard",
        Callback = function()
            local modes = { "Toggle", "Hold", "Always", "Press" }
            local current = Keybind:GetMode()
            local index = table.find(modes, current) or 1
            local nextMode = modes[(index % #modes) + 1]
            Keybind:SetMode(nextMode)
            log("Keybind mode changed to " .. nextMode, "Info")
        end,
    })

    -- ========================================================================
    -- DATA TAB: TABLE, TREE VIEW AND SCRIPT LOG
    -- ========================================================================

    local DataSection = DataTab:AddSection({
        Title = "Data components",
        Subtitle = "Search, sort, select and update script-owned data",
        Side = "Full",
    })

    local rows = {
        { Name = "WalkSpeed", Type = "Number", Value = 16 },
        { Name = "JumpPower", Type = "Number", Value = 50 },
        { Name = "TargetPart", Type = "String", Value = "Head" },
        { Name = "AutoFarm", Type = "Boolean", Value = false },
        { Name = "Theme", Type = "String", Value = "Uranium Lime" },
    }

    local DataTable = DataSection:AddDataTable({
        Title = "Configuration data table",
        Columns = {
            { Key = "Name", Title = "Setting", Width = 0.38 },
            { Key = "Type", Title = "Type", Width = 0.26 },
            { Key = "Value", Title = "Value", Width = 0.36 },
        },
        Data = rows,
        Searchable = true,
        Sortable = true,
        Height = 170,
        Callback = function(row)
            log("Selected data row: " .. tostring(row.Name), "Info")
        end,
    })

    local TreeView = DataSection:AddTreeView({
        Title = "Script options tree",
        Height = 190,
        Nodes = {
            {
                Title = "Character",
                Value = "character",
                Children = {
                    { Title = "WalkSpeed", Value = "WalkSpeed" },
                    { Title = "JumpPower", Value = "JumpPower" },
                },
            },
            {
                Title = "Targeting",
                Value = "targeting",
                Children = {
                    { Title = "Target part", Value = "TargetPart" },
                    { Title = "Auto farm", Value = "AutoFarm" },
                },
            },
            {
                Title = "Interface",
                Value = "interface",
                Children = {
                    { Title = "Theme", Value = "Theme" },
                },
            },
        },
        Callback = function(node)
            log("Tree node selected: " .. tostring(node.Title), "Success")
        end,
    })
    TreeView:ExpandAll()

    DataSection:AddButton({
        Title = "Update data table and tree",
        Icon = "refresh-cw",
        Callback = function()
            rows[1].Value = math.random(16, 40)
            DataTable:SetData(rows)
            TreeView:ExpandAll()
            log("Data table refreshed", "Success")
        end,
    })

    DataSection:AddButton({
        Title = "Filter table to 'Number'",
        Icon = "filter",
        Callback = function()
            DataTable:SetFilter("Number")
        end,
    })

    DataSection:AddButton({
        Title = "Clear table filter",
        Icon = "x",
        Callback = function()
            DataTable:SetFilter("")
        end,
    })

    -- ========================================================================
    -- CORE API TAB: EVENTS, STATE, PLUGINS, COMMANDS, DIAGNOSTICS
    -- ========================================================================

    local CoreSection = CoreTab:AddSection({
        Title = "Core API actions",
        Subtitle = "Run the newer library lifecycle and utility APIs",
        Side = "Full",
    })

    local customTypeName = "CompletenessQACounter"
    local customRegistered = Uranium:RegisterComponent(customTypeName, function(context, config)
        local value = 0
        local button = context.Create("TextButton", {
            Parent = context.Parent,
            Size = UDim2.new(1, 0, 0, 34),
            Text = (config.Title or "Custom counter") .. ": 0",
            BackgroundColor3 = context.Theme.ElementBg,
            TextColor3 = context.Theme.TextPrimary,
            TextSize = 11,
            AutoButtonColor = true,
        })

        local control = { Type = "QACounter", Value = value }
        function control:GetValue()
            return value
        end
        function control:SetValue(nextValue)
            value = math.max(0, math.floor(tonumber(nextValue) or 0))
            control.Value = value
            button.Text = (config.Title or "Custom counter") .. ": " .. tostring(value)
        end

        button.MouseButton1Click:Connect(function()
            control:SetValue(value + 1)
        end)

        return {
            Frame = button,
            Control = control,
            SearchText = config.Title or "Custom counter",
        }
    end)

    local CustomControl
    if customRegistered then
        CustomControl = CoreSection:AddCustom(customTypeName, {
            Title = "Registered custom component",
            Flag = "QA_CustomCounter",
        })
    end

    local commandHandle = Window:RegisterCommand({
        Name = "QA: Print diagnostics",
        Description = "Print Uranium component and connection diagnostics",
        Category = "QA",
        Keywords = "test diagnostics components connections",
        Callback = function()
            local diagnostics = Uranium:GetDiagnostics(Window)
            log(string.format(
                "Diagnostics | components=%d tabs=%d sections=%d connections=%d",
                diagnostics.Components,
                diagnostics.Tabs,
                diagnostics.Sections,
                diagnostics.Connections
            ))
        end,
    })

    local pluginLoaded = false
    local function togglePlugin()
        if pluginLoaded then
            Window:UnloadPlugin("CompletenessQAPlugin")
            pluginLoaded = false
            log("Local QA plugin unloaded", "Warning")
            return
        end

        local loaded, message = Window:LoadPlugin("CompletenessQAPlugin", {
            Init = function(library, context)
                local connection = context.On("CommandRegistered", function(command)
                    log("Plugin saw command: " .. tostring(command.Name), "Info")
                end)
                return function()
                    if connection then connection:Disconnect() end
                    log("Plugin cleanup callback executed", "Warning")
                end
            end,
        })

        pluginLoaded = loaded == true
        log(loaded and "Local QA plugin loaded" or ("Plugin load failed: " .. tostring(message)), loaded and "Success" or "Error")
    end

    CoreSection:AddButton({
        Title = "Run all interactive API checks",
        Icon = "play",
        Style = "Primary",
        Callback = function()
            passCount, failCount = 0, 0
            ResultsLog:Clear()
            log("Starting interactive API checks...", "Info")

            check("Container disabled inheritance", function()
                DisabledCard:SetDisabled(true)
                assert(InheritedChild:GetDisabled() == true, "child did not inherit Disabled")
                DisabledCard:SetDisabled(false)
                assert(InheritedChild:GetDisabled() == false, "child did not re-enable")
            end)

            check("Container child creation after disable", function()
                DisabledCard:SetDisabled(true)
                local lateChild = DisabledCard:AddToggle({ Title = "Late child probe" })
                assert(lateChild:GetDisabled() == true, "late child did not inherit Disabled")
                DisabledCard:SetDisabled(false)
                assert(lateChild:GetDisabled() == false, "late child did not re-enable")
                lateChild:Destroy()
            end)

            check("Dependency containers", function()
                DependencyMaster:SetValue(true, true)
                assert(DependencyBox:GetVisible() == true, "DependencyBox did not become visible")
                assert(DependencyGroupbox:GetVisible() == true, "DependencyGroupbox did not become visible")
                DependencyMaster:SetValue(false, true)
                assert(DependencyBox:GetVisible() == false, "DependencyBox did not hide")
                assert(DependencyGroupbox:GetVisible() == false, "DependencyGroupbox did not hide")
            end)

            check("Initial and runtime visibility", function()
                assert(InitiallyHidden:GetVisible() == false, "Visible=false was ignored")
                InitiallyHidden:SetVisible(true)
                assert(InitiallyHidden:GetVisible() == true, "SetVisible(true) failed")
                InitiallyHidden:SetVisible(false)
            end)

            check("Toggle / checkbox aliases and flags", function()
                assert(MovementEnabled.Type == "Toggle", "Checkbox alias type changed")
                MovementEnabled:SetValue(false, true)
                assert(Uranium.StateManager:Get("QA_MovementEnabled") == false, "flag was not synchronized")
                MovementEnabled:SetValue(true, true)
            end)

            check("Input MaxLength and validation", function()
                LimitedInput:SetValue("ABCDEFGHIJKLMN", true)
                assert(LimitedInput:GetValue() == "ABCDEFGHIJKL", "MaxLength limit failed")
                assert(LimitedInput:Validate(), "Required input validation failed")
            end)

            check("KeyBox validation and submit", function()
                KeyBox:SetValue("WRONG", true)
                local invalid = KeyBox:Submit()
                assert(invalid == false, "KeyBox accepted an invalid value")
                KeyBox:SetValue("URANIUM", true)
                assert(KeyBox:Submit() == true, "KeyBox rejected its valid value")
            end)

            check("TextArea character limit", function()
                TextArea:SetValue(string.rep("A", 220), true)
                assert(#TextArea:GetValue() == 180, "TextArea MaxCharacters failed")
            end)

            check("Numeric input range", function()
                Numeric:SetValue(125, true)
                assert(Numeric:GetValue() == 125, "NumericInput SetValue failed")
            end)

            check("SearchBox validation", function()
                SearchBox:SetValue("ok", true)
                assert(SearchBox:Validate(), "valid SearchBox value rejected")
            end)

            check("Radio and segmented controls", function()
                assert(Radio:SetValue("performance", true), "RadioGroup rejected value")
                assert(Radio:GetValue() == "performance", "RadioGroup value mismatch")
                assert(Segmented:SetValue("High", true), "SegmentedControl rejected value")
                assert(Segmented:GetValue() == "High", "SegmentedControl value mismatch")
            end)

            check("Dropdown option maps, images and updates", function()
                MappedDropdown:SetValue("balanced", true)
                assert(MappedDropdown:GetValue() == "balanced", "mapped dropdown value mismatch")
                assert(#MappedDropdown:GetActiveValues() == 3, "mapped dropdown active values mismatch")
                assert(MappedDropdown:GetValueImage("safe") == "rbxassetid://123456", "value image lookup failed")
                assert(MappedDropdown:GetValueImage("turbo") == "rbxassetid://654321", "added value image lookup failed")
                SearchDropdown:SetDisabledValues({ "two", "four" })
                assert(#SearchDropdown:GetActiveValues() == 2, "search dropdown disabled values mismatch")
                assert(SearchDropdown:GetValue().one == true, "searchable dropdown selection mismatch")
            end)

            check("Slider runtime range and formatting methods", function()
                Slider:SetMin(0)
                Slider:SetMax(200)
                Slider:SetPrefix("~")
                Slider:SetSuffix(" pts")
                Slider:SetValue(125, true)
                assert(Slider:GetValue() == 125, "slider value mismatch")
            end)

            check("Color transparency API", function()
                assert(Color:SetTransparency(0.65, true), "SetTransparency failed")
                assert(Color:GetTransparency() == 0.65, "transparency value mismatch")
                assert(Color:SetValueRGB(Color3.fromRGB(90, 180, 230), 0.4, true), "SetValueRGB failed")
                assert(Color:GetTransparency() == 0.4, "RGB + transparency update failed")
            end)

            check("Keybind modes and key assignment", function()
                assert(Keybind:SetMode("Always"), "SetMode Always failed")
                assert(Keybind:GetState() == true, "Always mode should be active")
                assert(Keybind:SetMode("Press"), "SetMode Press failed")
                assert(Keybind:GetState() == false, "Press mode should not stay active")
                assert(Keybind:SetKey(Enum.KeyCode.G), "SetKey failed")
                assert(Keybind:GetKey() == Enum.KeyCode.G, "GetKey mismatch")
                Keybind:SetMode("Toggle")
            end)

            check("DataTable search, sort and selection", function()
                DataTable:SetFilter("WalkSpeed")
                DataTable:SetSort("Name", true)
                assert(#DataTable:GetData() == 5, "DataTable data copy failed")
                assert(DataTable:SetValue(rows[1], true), "DataTable selection failed")
                assert(DataTable:GetSelected() == rows[1], "DataTable selected row mismatch")
                DataTable:SetFilter("")
            end)

            check("TreeView selection and expansion", function()
                TreeView:ExpandAll()
                assert(TreeView:SetValue("WalkSpeed", true), "TreeView rejected a valid node")
                assert(TreeView:GetValue() == "WalkSpeed", "TreeView value mismatch")
                TreeView:CollapseAll()
            end)

            check("Log append, read and clear", function()
                ResultsLog:Append("Temporary entry", "Info")
                local entries = ResultsLog:GetEntries()
                assert(#entries > 0, "Log did not retain entries")
                assert(type(entries[#entries].Message) == "string", "Log entry is malformed")
            end)

            check("Empty state, spacer and common control methods", function()
                EmptyState:SetTitle("Updated empty state")
                EmptyState:SetDescription("The text can be changed at runtime.")
                EmptyState:SetIcon("inbox")
                SpacerAlias:SetHeight(18)
                assert(SpacerAlias:GetHeight() == 18, "AddSpacer alias methods failed")
                assert(VisibilityTarget:SetTitle("Updated visibility title"), "SetTitle failed")
                assert(VisibilityTarget:SetDescription("Updated at runtime"), "SetDescription failed")
                assert(VisibilityTarget:SetTooltip("QA tooltip"), "SetTooltip failed")
            end)

            check("Localization helpers", function()
                local previousLocale = Uranium.Locale
                Uranium:RegisterLocale("qa", { ready = "QA ready" })
                assert(Uranium:SetLocale("qa"), "SetLocale failed")
                assert(Uranium:T("ready") == "QA ready", "translation lookup failed")
                assert(Uranium:SetLocale(previousLocale), "could not restore previous locale")
                local valid, normalized = Uranium.Validation.Number("25", 0, 100)
                assert(valid and normalized == 25, "validation number helper failed")
            end)

            check("Custom component registration and value", function()
                assert(customRegistered == true, "component type was not registered")
                assert(CustomControl ~= nil, "custom component did not construct")
                CustomControl:SetValue(5, true)
                assert(CustomControl:GetValue() == 5, "custom component value mismatch")
            end)

            check("Window and tab configuration APIs", function()
                assert(LayoutTab:SetTitle("Layout QA"), "Tab SetTitle failed")
                assert(LayoutTab:SetIcon("layout-dashboard"), "Tab SetIcon failed")
                assert(LayoutTab:SetOrder(1) and LayoutTab:GetOrder() == 1, "Tab ordering failed")
                assert(Window:SetTitle("Uranium | QA Passed"), "Window SetTitle failed")
                assert(Window:GetTitle() == "Uranium | QA Passed", "Window title mismatch")
                assert(Window:SetSidebarWidth(238) == 238, "SetSidebarWidth failed")
                assert(Window:SetCompact(true) and Window:IsSidebarCollapsed(), "SetCompact(true) failed")
                assert(Window:SetCompact(false) and not Window:IsSidebarCollapsed(), "SetCompact(false) failed")
                assert(Window:SetAlwaysOnTop(true) and Window:GetAlwaysOnTop(), "AlwaysOnTop failed")
                assert(Window:SetAlwaysOnTop(false), "AlwaysOnTop reset failed")
                assert(Window:SetPosition(UDim2.fromScale(0.5, 0.5)), "SetPosition failed")
                assert(Window:SetSize(UDim2.fromOffset(960, 640)), "SetSize failed")
            end)

            check("Command registration and execution", function()
                assert(commandHandle ~= nil, "command registration failed")
                local executed = false
                local temporary = Window:RegisterCommand({
                    Name = "QA temporary command",
                    Callback = function() executed = true end,
                })
                assert(temporary ~= nil, "temporary command registration failed")
                Window:ExecuteCommand("QA temporary command")
                assert(executed, "command callback did not run")
                temporary:Destroy()
            end)

            check("Plugin load and unload", function()
                togglePlugin()
                assert(pluginLoaded, "plugin did not load")
                assert(Window:UnloadPlugin("CompletenessQAPlugin"), "plugin unload returned false")
                pluginLoaded = false
            end)

            check("State and performance diagnostics", function()
                local diagnostics = Uranium:GetDiagnostics(Window)
                local performance = Uranium:GetPerformanceStats()
                assert(type(diagnostics.Components) == "number", "component diagnostics missing")
                assert(type(diagnostics.Connections) == "number", "connection diagnostics missing")
                assert(type(performance.CallbackCalls) == "number", "performance metrics missing")
            end)

            report()
        end,
    })

    CoreSection:AddButton({
        Title = "Open command palette",
        Icon = "command",
        Callback = function()
            Window:OpenCommandPalette()
        end,
    })

    CoreSection:AddButton({
        Title = "Execute diagnostics command",
        Icon = "terminal",
        Callback = function()
            Window:ExecuteCommand("QA: Print diagnostics")
        end,
    })

    CoreSection:AddButton({
        Title = "Load / unload local plugin",
        Icon = "plug",
        Callback = togglePlugin,
    })

    CoreSection:AddButton({
        Title = "Show notification with actions",
        Icon = "bell",
        Callback = function()
            local notification = Uranium:Notify({
                Title = "Persistent notification",
                Content = "Test the action buttons and progress update.",
                Persistent = true,
                Actions = {
                    {
                        Title = "Continue",
                        Primary = true,
                        Callback = function(handle)
                            handle:Dismiss()
                            log("Notification action: Continue", "Success")
                        end,
                    },
                    {
                        Title = "Later",
                        Callback = function(handle)
                            handle:Dismiss()
                            log("Notification action: Later", "Info")
                        end,
                    },
                },
            })
            if notification and notification.SetProgress then
                notification:SetProgress(0.65)
            end
        end,
    })

    CoreSection:AddButton({
        Title = "Open dialog test",
        Icon = "message-square",
        Callback = function()
            Window:CreateDialog({
                Title = "Uranium dialog test",
                Description = "This dialog checks the confirm and cancel actions. Only one dialog should be visible at a time.",
                ConfirmText = "Continue",
                CancelText = "Cancel",
                OnConfirm = function() log("Dialog confirmed", "Success") end,
                OnCancel = function() log("Dialog cancelled", "Warning") end,
            })
        end,
    })

    CoreSection:AddButton({
        Title = "Print diagnostics",
        Icon = "activity",
        Callback = function()
            local diagnostics = Uranium:GetDiagnostics(Window)
            local performance = Uranium:GetPerformanceStats()
            log(string.format(
                "Components: %d | Flags: %d | Connections: %d | Callbacks: %d | Errors: %d",
                diagnostics.Components,
                diagnostics.Flags,
                diagnostics.Connections,
                performance.CallbackCalls,
                performance.CallbackErrors
            ))
        end,
    })

    CoreSection:AddButton({
        Title = "Show hidden control",
        Icon = "eye",
        Callback = function()
            InitiallyHidden:SetVisible(true)
            InitiallyHidden:SetDisabled(false)
        end,
    })

    -- ========================================================================
    -- ADDONS TAB: THEMEMANAGER, SAVEMANAGER, WATERMARK, KEYBIND LIST
    -- ========================================================================

    local AddonsSection = AddonsTab:AddSection({
        Title = "Optional addons",
        Subtitle = "The addon modules are loaded from the same pinned revision",
        Side = "Full",
    })

    local ThemeManager = loadOptional("ThemeManager.lua")
    local SaveManager = loadOptional("SaveManager.lua")
    local Watermark = loadOptional("Watermark.lua")
    local KeybindList = loadOptional("KeybindList.lua")

    if ThemeManager then
        local themeOk, themeError = pcall(function()
            ThemeManager:SetLibrary(Uranium)
            ThemeManager:SetFolder("Uranium/CompletenessTest")
            ThemeManager:ApplyToTab(AddonsTab)
        end)
        log(themeOk and "ThemeManager loaded" or ("ThemeManager failed: " .. tostring(themeError)), themeOk and "Success" or "Error")
    else
        log("ThemeManager unavailable", "Warning")
    end

    if SaveManager then
        local saveOk, saveError = pcall(function()
            SaveManager:SetLibrary(Uranium)
            SaveManager:IgnoreThemeSettings()
            SaveManager:SetFolder("Uranium/CompletenessTest")
            SaveManager:SetHistoryLimit(10)
            SaveManager:BuildConfigSection(AddonsTab)
        end)
        log(saveOk and "SaveManager loaded (profile actions are manual)" or ("SaveManager failed: " .. tostring(saveError)), saveOk and "Success" or "Error")
    else
        log("SaveManager unavailable", "Warning")
    end

    if Watermark then
        local watermarkOk, watermarkError = pcall(function()
            Watermark:SetLibrary(Uranium)
            Watermark:Create({
                Title = "Uranium QA",
                ShowFPS = true,
                ShowPing = true,
                Visible = true,
            })
        end)
        log(watermarkOk and "Watermark loaded" or ("Watermark failed: " .. tostring(watermarkError)), watermarkOk and "Success" or "Error")
        if watermarkOk then
            AddonsSection:AddToggle({
                Title = "Show watermark",
                Default = true,
                CountAsModule = false,
                Callback = function(state) Watermark:SetVisible(state) end,
            })
        end
    end

    if KeybindList then
        local keyListOk, keyListError = pcall(function()
            KeybindList:SetLibrary(Uranium, Window)
            KeybindList:Create({
                Title = "Active modules",
                Visible = true,
            })
        end)
        log(keyListOk and "KeybindList loaded" or ("KeybindList failed: " .. tostring(keyListError)), keyListOk and "Success" or "Error")
        if keyListOk then
            AddonsSection:AddToggle({
                Title = "Show active modules HUD",
                Default = true,
                CountAsModule = false,
                Callback = function(state) KeybindList:SetVisible(state) end,
            })
        end
    end

    -- ========================================================================
    -- GLOBAL STATE / THEME EVENTS AND CLEANUP
    -- ========================================================================

    local stateConnection = Uranium:On("StateChanged", function(flag, value, previous)
        if flag and string.sub(tostring(flag), 1, 3) == "QA_" then
            log("State: " .. tostring(flag) .. " = " .. tostring(value), "Info")
        end
    end)

    local themeConnection
    if Uranium.OnThemeChanged then
        themeConnection = Uranium:OnThemeChanged(function()
            log("Theme changed", "Info")
        end)
    end

    Window:On("ControlChanged", function(control, value)
        if control and control.Type then
            log("Control changed: " .. tostring(control.Type), "Info")
        end
    end)

    Window:OnUnload(function()
        if stateConnection then stateConnection:Disconnect() end
        if themeConnection and themeConnection.Disconnect then themeConnection:Disconnect() end
        if pluginLoaded then Window:UnloadPlugin("CompletenessQAPlugin") end
        if commandHandle then commandHandle:Destroy() end
        if customRegistered then Uranium:UnregisterComponent(customTypeName) end
        if Watermark then pcall(function() Watermark:Destroy() end) end
        if KeybindList then pcall(function() KeybindList:Destroy() end) end
        log("Window cleanup completed", "Success")
    end)

    log("Interactive completeness test loaded. Open Core API > Run all interactive API checks.", "Success")
    log("Pinned source revision: " .. SOURCE_COMMIT, "Info")
end, function(message)
    if debug and debug.traceback then
        return debug.traceback(tostring(message), 2)
    end
    return tostring(message)
end)

if not ok then
    if Window then
        pcall(function() Window:Unload() end)
    end
    error("[Uranium QA] Failed to create the interactive test:\n" .. tostring(failure))
end
