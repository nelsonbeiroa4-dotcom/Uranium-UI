--[[
    Uranium UI - Library Composition Smoke Test
    Target branch: feature/library-completeness
    Run manually inside a Roblox client/executor. This covers public API construction,
    nested composition, flags, settings and deterministic cleanup. Visual responsive QA
    still needs to be performed in a real client at multiple viewport sizes.
]]

local base = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/feature/library-completeness/src/"
local function loadModule(name)
    local source = game:HttpGet(base .. name)
    local chunk, compileError = loadstring(source)
    assert(chunk, compileError or ("Could not compile " .. name))
    return chunk()
end

local Uranium = loadModule("Uranium.lua")
local Window
local ok, failure = xpcall(function()
    Window = Uranium:CreateWindow({
        Title = "Uranium Composition QA",
        Size = UDim2.fromOffset(900, 580),
        Position = UDim2.fromScale(0.5, 0.5),
        ToggleKey = Enum.KeyCode.RightControl,
        AlwaysOnTop = false,
        Responsive = true,
        Debug = true,
    })

    -- A new library window must not be pre-populated with tabs or controls.
    assert(#Window._Tabs == 0, "New Window should start with zero tabs")
    assert(next(Window._Categories) == nil, "New Window should start with zero categories")

    local Tab = Window:CreateTab({
        Name = "Composition",
        Title = "Composition",
        Icon = "layers",
    })
    local Section = Tab:AddSection({
        Title = "Building blocks",
        Subtitle = "Containers and nested components",
        Side = "Full",
    })

    -- Vertical/card composition and nested standard controls.
    local Card = Section:AddCard({
        Title = "Movement",
        Description = "A reusable card with standard components",
        Icon = "move",
        Gap = 8,
    })
    local Enabled = Card:AddCheckbox({
        Title = "Enable movement",
        Default = true,
        Flag = "QA_MovementEnabled",
    })
    assert(Enabled.Type == "Toggle", "Checkbox must preserve Toggle semantics")
    assert(Enabled:GetValue() == true, "Nested checkbox default failed")
    Enabled:SetValue(false, true)
    assert(Uranium.StateManager:Get("QA_MovementEnabled") == false, "Nested checkbox flag did not sync")

    local Amount = Card:AddSlider({
        Title = "Movement amount",
        Min = 0,
        Max = 100,
        Default = 25,
        Suffix = " units",
        FormatDisplayValue = function(_, value) return tostring(value) .. "u" end,
        Flag = "QA_MovementAmount",
    })
    Amount:SetMin(-10)
    Amount:SetMax(200)
    Amount:SetValue(75, true)
    Amount:SetSuffix(" px")
    Amount:SetPrefix("~")
    assert(Amount:SetPrefix("≈"), "Slider SetPrefix failed")
    assert(Amount:GetValue() == 75, "Slider runtime range/value methods failed")

    local EditableSlider = Section:AddSlider({
        Title = "Editable slider",
        Min = 0,
        Max = 100,
        Default = 15,
        Prefix = "$",
        Suffix = " USD",
        AllowRightClickInput = true,
    })
    EditableSlider:SetValue(42, true)
    assert(EditableSlider:GetValue() == 42, "Editable slider construction failed")

    -- Row and grid containers.
    local Row = Section:AddRow({ Title = "Inline", Gap = 8 })
    local RowLeft = Row:AddToggle({ Title = "Left", Default = false, Flag = "QA_RowLeft" })
    local RowRight = Row:AddToggle({ Title = "Right", Default = true, Flag = "QA_RowRight" })
    assert(RowLeft:GetValue() == false and RowRight:GetValue() == true, "Row children did not construct")

    local Grid = Section:AddGrid({ Title = "Grid", Columns = 2, Gap = 10, CellHeight = 58 })
    Grid:AddBadge({ Text = "Ready", Variant = "Success" })
    local GridToggle = Grid:AddToggle({ Title = "Grid toggle", Flag = "QA_GridToggle" })
    Grid:SetColumns(3)
    Grid:SetSpacing(12)
    assert(GridToggle ~= nil, "Grid child did not construct")

    local Stack = Section:AddStack({ Title = "Stack" })
    Stack:AddLabel("Stacked content")
    Stack:AddButton({ Title = "Nested action", Callback = function() end })

    -- Nested container search metadata must propagate without recursive calls.
    local SearchContainer = Section:AddContainer({ Title = "Search root", Layout = "Vertical" })
    SearchContainer:AddToggle({ Title = "Nested Search Target", Flag = "QA_SearchNested" })
    assert(
        SearchContainer._RegisteredItem
            and string.find(SearchContainer._RegisteredItem.SearchText, "nested search target", 1, true),
        "Nested child search text was not propagated"
    )

    -- Input length, validation, key box, and dropdown configuration.
    local Color = Section:AddColorPicker({
        Title = "Color with alpha",
        Default = Color3.fromRGB(100, 160, 220),
        Transparency = 0.25,
        Flag = "QA_Color",
    })
    assert(Color:GetTransparency() == 0.25, "Color picker transparency default failed")
    assert(Color:SetTransparency(0.75, true), "Color picker transparency setter failed")
    assert(Color:GetTransparency() == 0.75, "Color picker transparency update failed")
    assert(Color:SetValueRGB(Color3.fromRGB(200, 120, 80), 0.5, true), "Color picker RGB+alpha setter failed")
    assert(Color:GetTransparency() == 0.5, "Color picker SetValueRGB transparency failed")

    local Input = Section:AddInput({
        Title = "Short code",
        Default = "123456",
        MaxLength = 4,
        AllowEmpty = false,
        Flag = "QA_ShortCode",
    })
    assert(Input:GetValue() == "1234", "Input MaxLength was not applied to Default")
    Input:SetValue("abcdef", true)
    assert(Input:GetValue() == "abcd", "Input MaxLength was not applied to SetValue")

    local KeyBox = Section:AddKeyBox({
        Title = "Access phrase",
        Default = "uranium",
        MaxLength = 12,
        Validation = { Required = true, MinLength = 3 },
        VerifyValue = function(value) return value == "uranium", "Unexpected phrase" end,
        Flag = "QA_KeyBox",
    })
    assert(KeyBox:Submit(), "KeyBox validation/submit failed")
    assert(KeyBox:GetValue() == "uranium", "KeyBox value failed")

    local Dropdown = Section:AddDropdown({
        Title = "Mode",
        Values = { "Safe", "Fast", "Experimental" },
        Default = "Safe",
        DisabledValues = { "Experimental" },
        FormatDisplayValue = function(value) return string.upper(value) end,
        Flag = "QA_Dropdown",
    })
    Dropdown:AddValues({ "Balanced" })
    assert(#Dropdown:GetActiveValues() == 3, "Dropdown active option filtering failed")
    Dropdown:SetDisabledValues({ "Experimental", "Fast" })
    assert(#Dropdown:GetActiveValues() == 2, "Dropdown disabled option update failed")
    Dropdown:SetValue("Balanced", true)
    assert(Dropdown:GetValue() == "Balanced", "Dropdown value update failed")

    local MappedDropdown = Section:AddDropdown({
        Title = "Mapped values",
        Values = {
            safe = "Safe mode",
            fast = "Fast mode",
        },
        Default = "safe",
        ValueImages = {
            safe = "rbxassetid://123456",
        },
        DisabledValues = { "fast" },
        FormatDisplayValue = function(value, option)
            return option and option.Label and (option.Label .. " [" .. tostring(value) .. "]") or tostring(value)
        end,
    })
    assert(MappedDropdown:GetValue() == "safe", "Mapped dropdown default should use the stable value")
    assert(#MappedDropdown:GetActiveValues() == 1 and MappedDropdown:GetActiveValues()[1] == "safe", "Mapped dropdown active values failed")
    assert(MappedDropdown:GetValueImage("safe") == "rbxassetid://123456", "Dropdown value image lookup failed")
    MappedDropdown:AddValueImages({ balanced = "rbxassetid://777777" })
    assert(MappedDropdown:GetValueImage("balanced") == "rbxassetid://777777", "Dropdown AddValueImages failed")
    assert(MappedDropdown:SetText("Updated mapped values"), "Dropdown SetText failed")
    MappedDropdown:SetValueImages({ fast = "rbxassetid://654321" })
    assert(MappedDropdown:GetValueImage("fast") == "rbxassetid://654321", "Dropdown value image update failed")
    MappedDropdown:AddValues({ balanced = "Balanced mode" })
    assert(#MappedDropdown:GetActiveValues() == 2, "Mapped dropdown AddValues failed")

    local SearchDropdown = Section:AddDropdown({
        Title = "Searchable mode",
        Searchable = true,
        Values = {
            one = "First option",
            two = "Second option",
            three = "Third option",
        },
        Default = { "one" },
        Multi = true,
        DisabledValues = { "three" },
        ValueImages = { one = "rbxassetid://123456" },
    })
    assert(SearchDropdown ~= nil, "Searchable=true did not route to SearchDropdown")
    assert(SearchDropdown:GetValue().one == true, "Searchable mapped option default failed")
    assert(#SearchDropdown:GetActiveValues() == 2, "Search dropdown active values failed")
    assert(SearchDropdown:GetValueImage("one") == "rbxassetid://123456", "Search dropdown value image failed")
    SearchDropdown:AddValues({ four = "Fourth option" })
    assert(#SearchDropdown:GetActiveValues() == 3, "Search dropdown AddValues failed")
    SearchDropdown:SetDisabledValues({ "two", "three" })
    assert(#SearchDropdown:GetActiveValues() == 2, "Search dropdown SetDisabledValues failed")
    local SearchableAlias = Section:AddSearchableDropdown({
        Title = "Search alias",
        Values = { alpha = "Alpha", beta = "Beta" },
        Default = "alpha",
    })
    assert(SearchableAlias:GetValue() == "alpha", "AddSearchableDropdown alias failed")

    -- Groupbox and Tabbox reuse the same control builders.
    local Group = Section:AddGroupbox({ Title = "Advanced" })
    local GroupToggle = Group:AddToggle({ Title = "Group toggle", Flag = "QA_GroupToggle" })
    local GroupSlider = Group:AddSlider({ Title = "Group slider", Min = 0, Max = 10, Default = 5 })
    GroupSlider:SetValue(8, true)
    assert(GroupToggle and GroupSlider:GetValue() == 8, "Groupbox nested builder failed")
    Group:SetDisabled(true)
    local AddedWhileDisabled = Group:AddInput({ Title = "Added after disable" })
    assert(AddedWhileDisabled:GetDisabled() == true, "New Groupbox children must inherit disabled state")
    Group:SetDisabled(false)
    assert(AddedWhileDisabled:GetDisabled() == false, "Groupbox children must re-enable with their parent")

    local DisabledContainer = Section:AddCard({ Title = "Disabled container", Disabled = true })
    local InheritedChild = DisabledContainer:AddToggle({ Title = "Inherited disabled" })
    assert(InheritedChild:GetDisabled() == true, "New container children must inherit disabled state")
    DisabledContainer:SetDisabled(false)
    assert(InheritedChild:GetDisabled() == false, "Container re-enable must propagate to children")
    DisabledContainer:SetDisabled(true)
    assert(InheritedChild:GetDisabled() == true, "Container disable must propagate to existing children")

    local Tabbox = Section:AddTabbox({ Title = "Profiles" })
    local General = Tabbox:AddTab("General")
    local ProfileToggle = General:AddToggle({ Title = "Profile toggle", Flag = "QA_ProfileToggle" })
    local Advanced = Tabbox:AddTab("Advanced")
    local ProfileAmount = Advanced:AddNumericInput({ Title = "Profile amount", Min = 0, Max = 20, Default = 10 })
    Advanced:Select()
    assert(ProfileToggle and ProfileAmount:GetValue() == 10, "Tabbox nested component API failed")

    local Foldout = Section:AddCollapsible({ Title = "Optional", DefaultExpanded = false })
    local FoldoutToggle = Foldout:AddToggle({ Title = "Inside foldout", Flag = "QA_FoldoutToggle" })
    Foldout:SetExpanded(true)
    assert(FoldoutToggle ~= nil and Foldout.Expanded == true, "Collapsible composition failed")

    local Blank = Section:AddBlank({ Height = 14 })
    assert(Blank:GetHeight() == 14, "Blank spacer height failed")
    Blank:SetHeight(22)
    assert(Blank:GetHeight() == 22, "Blank spacer update failed")

    -- Component-level common options, event and clean-up behavior.
    local Hidden = Section:AddToggle({
        Title = "Initially hidden",
        Visible = false,
        Disabled = true,
        Flag = "QA_Hidden",
    })
    assert(Hidden:GetVisible() == false, "Initial Visible option failed")
    assert(Hidden:GetDisabled() == true, "Initial Disabled option failed")
    Hidden:SetVisible(true)
    Hidden:SetDisabled(false)

    local DependencyMaster = Section:AddToggle({
        Title = "Dependency master",
        Default = false,
        Flag = "QA_DependencyMaster",
    })
    local ManuallyHiddenDependent = Section:AddToggle({
        Title = "Manual hidden dependent",
        Visible = false,
        Dependency = { Flag = "QA_DependencyMaster", Value = true },
        Flag = "QA_ManualHiddenDependent",
    })
    DependencyMaster:SetValue(true, true)
    assert(ManuallyHiddenDependent:GetVisible() == false, "Dependency must not override manual visibility")
    ManuallyHiddenDependent:SetVisible(true)
    assert(ManuallyHiddenDependent:GetVisible() == true, "Manual visibility should be restored while dependency is satisfied")
    DependencyMaster:SetValue(false, true)
    assert(ManuallyHiddenDependent:GetVisible() == false, "Unsatisfied hide dependency should hide the control")

    local ManuallyDisabledDependent = Section:AddToggle({
        Title = "Manual disabled dependent",
        Disabled = true,
        Dependency = { Flag = "QA_DependencyMaster", Value = true },
        DependencyOptions = { Mode = "Disable" },
        Flag = "QA_ManualDisabledDependent",
    })
    DependencyMaster:SetValue(true, true)
    assert(ManuallyDisabledDependent:GetDisabled() == true, "Dependency must preserve manual disabled state")
    ManuallyDisabledDependent:SetDisabled(false)
    assert(ManuallyDisabledDependent:GetDisabled() == false, "Manual disabled state should clear when dependency is satisfied")
    DependencyMaster:SetValue(false, true)
    assert(ManuallyDisabledDependent:GetDisabled() == true, "Unsatisfied disable dependency should disable the control")

    local Destroyed = false
    SearchContainer:AddToggle({ Title = "Child to destroy", Flag = "QA_DestroyChild" })
    local child = SearchContainer._Children[#SearchContainer._Children]
    child:OnDestroy(function() Destroyed = true end)
    SearchContainer:Destroy()
    assert(Destroyed, "Container did not destroy its child components")
    assert(Uranium.StateManager:Get("QA_DestroyChild") == nil, "Destroyed child flag was not unregistered")

    -- Keybind state modes and window/tab configuration methods.
    local Keybind = Section:AddKeybind({
        Title = "Action",
        Default = false,
        Mode = "Toggle",
        Flag = "QA_Keybind",
    })
    assert(Keybind:GetKey() == nil, "Explicit unbound keybind default failed")
    assert(Keybind:GetState() == false, "Unbound keybind should not report an active state")
    assert(Keybind:SetMode("Always") and Keybind:GetState(), "Keybind Always mode failed")
    assert(Keybind:SetMode("Press") and Keybind:GetMode() == "Press", "Keybind Press mode failed")
    assert(Keybind:GetState() == false, "Press mode must not retain an old active state")
    assert(Keybind:SetKey(Enum.KeyCode.G) and Keybind:GetKey() == Enum.KeyCode.G, "Keybind SetKey failed")

    assert(Tab:SetIcon("settings"), "Tab SetIcon failed")
    assert(Tab:SetOrder(3) and Tab:GetOrder() == 3, "Tab ordering API failed")
    assert(Window:SetTitle("Uranium QA") and Window:GetTitle() == "Uranium QA", "Window title API failed")
    assert(Window:SetToggleKey(Enum.KeyCode.RightAlt) and Window:GetToggleKey() == Enum.KeyCode.RightAlt, "Toggle key API failed")
    assert(Window:SetSidebarWidth(238) == 238 and Window:GetSidebarWidth() == 238, "Sidebar width API failed")
    assert(Window:SetCompact(true) and Window:IsSidebarCollapsed(), "Compact sidebar API failed")
    assert(Window:SetCompact(false) and not Window:IsSidebarCollapsed(), "Expanded sidebar API failed")
    assert(Window:SetAlwaysOnTop(true) and Window:GetAlwaysOnTop(), "Always-on-top API failed")
    assert(Window:SetPosition(UDim2.fromScale(0.5, 0.5)), "Window SetPosition failed")
    assert(Window:SetSize(UDim2.fromOffset(880, 560)), "Window SetSize failed")

    -- Final clean-up.
    Window:Unload()
    assert(Window._Unloaded, "Window unload did not complete")
end, function(message)
    if debug and debug.traceback then return debug.traceback(tostring(message), 2) end
    return tostring(message)
end)

if Window and not Window._Unloaded then
    pcall(function() Window:Unload() end)
end

if not ok then
    error("[Uranium Composition Smoke Test] FAILED:\n" .. tostring(failure))
end

print("[Uranium] Library composition smoke test passed")
