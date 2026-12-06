--[[
    Uranium UI v2.7.0 - Script Toolkit smoke test

    Run this manually in a Roblox client/executor.
    This checks public API construction, state, callbacks and cleanup.
    It does not replace visual/responsive testing on different screen sizes.
]]

local base = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/"

local function loadModule(file)
    local source = game:HttpGet(base .. file)
    local chunk, compileError = loadstring(source)
    assert(chunk, compileError or ("Could not compile " .. file))
    return chunk()
end

local Uranium = loadModule("Uranium.lua")
local SaveManager = loadModule("SaveManager.lua")
local Window

local pluginCleaned = false

local ok, failure = xpcall(function()
    Window = Uranium:CreateWindow({
        Title = "Uranium Toolkit Smoke Test",
        Debug = true,
        Responsive = true,
    })

    local Tab = Window:CreateTab({ Name = "Smoke", Title = "Smoke Test" })
    local Section = Tab:AddSection({ Title = "Controls", Side = "Full" })

    -- Dependency and central flag registration.
    local Master = Section:AddToggle({
        Title = "Master",
        Default = true,
        Flag = "SmokeMaster",
    })
    local Dependent = Section:AddToggle({
        Title = "Dependent",
        Default = false,
        Flag = "SmokeDependent",
        Dependency = { Flag = "SmokeMaster", Value = true },
        DependencyOptions = { Mode = "Disable" },
    })
    assert(Uranium.Flags.SmokeMaster == Master, "Flag registration failed")
    assert(Dependent:GetDisabled() == false, "Dependency initial state failed")
    Master:SetValue(false)
    assert(Dependent:GetDisabled() == true, "Dependency disable failed")
    Master:SetValue(true)
    assert(Dependent:GetDisabled() == false, "Dependency re-enable failed")

    -- New option controls and aliases.
    local Radio = Section:AddRadioGroup({
        Title = "Mode",
        Options = { "A", "B" },
        Default = "A",
        Flag = "SmokeRadio",
    })
    Radio:SetValue("B")
    assert(Radio:GetValue() == "B", "RadioGroup failed")

    local Segmented = Section:AddSegmentedControl({
        Title = "Layout",
        Options = { "Compact", "Normal" },
        Default = "Compact",
        Flag = "SmokeSegmented",
    })
    Segmented:SetValue("Normal")
    assert(Segmented:GetValue() == "Normal", "SegmentedControl failed")

    local Search = Section:AddSearchBox({
        Title = "Search",
        Default = "alpha",
        Validation = { MinLength = 2, MaxLength = 20 },
        Flag = "SmokeSearch",
    })
    assert(Search:Validate(), "SearchBox validation failed")
    Search:SetValue("x", true)
    assert(not Search:Validate(), "SearchBox invalid input was accepted")

    local Numeric = Section:AddStepper({
        Title = "Amount",
        Min = 0,
        Max = 100,
        Default = 10,
        Step = 5,
        Flag = "SmokeNumeric",
    })
    Numeric:SetValue(25, true)
    assert(Numeric:GetValue() == 25, "Stepper alias failed")

    local KeyPicker = Section:AddKeyPicker({
        Title = "Action key",
        Default = Enum.KeyCode.F,
        Flag = "SmokeKey",
    })
    assert(KeyPicker.Value == Enum.KeyCode.F, "KeyPicker alias failed")

    -- Nested Groupbox and Tabbox controls keep their Flags.
    local Group = Section:AddGroupbox({ Title = "Grouped options" })
    local GroupToggle = Group:AddToggle({
        Title = "Grouped toggle",
        Default = true,
        Flag = "SmokeGroupToggle",
    })
    GroupToggle:SetValue(false)
    assert(Uranium.Flags.SmokeGroupToggle == GroupToggle, "Nested Groupbox flag missing")

    local GroupTabs = Section:AddTabbox({ Title = "Profiles" })
    local General = GroupTabs:AddTab("General")
    local ProfileToggle = General:AddToggle({
        Title = "Profile enabled",
        Default = true,
        Flag = "SmokeProfileEnabled",
    })
    local Advanced = GroupTabs:AddTab("Advanced")
    Advanced:Select()
    assert(ProfileToggle:GetValue() == true, "Tabbox nested control failed")

    -- Data-oriented controls (not charts or 3D visualizers).
    local Data = Section:AddDataTable({
        Title = "Targets",
        Columns = {
            { Title = "Name", Key = "Name", Width = 0.6 },
            { Title = "ID", Key = "Id", Width = 0.4 },
        },
        Data = {
            { Name = "Alpha", Id = 1 },
            { Name = "Beta", Id = 2 },
        },
        Searchable = true,
        Sortable = true,
    })
    Data:SetFilter("Beta")
    Data:SetSort("Id", false)
    Data:SetFilter("")
    Data:SetValue(1)
    assert(Data:GetValue().Name == "Alpha", "DataTable selection failed")

    local Tree = Section:AddTreeView({
        Title = "Tree",
        Flag = "SmokeTree",
        Nodes = {
            { Id = "root", Title = "Root", Children = {
                { Id = "child", Title = "Child", Value = "child-value" },
            } },
        },
    })
    Tree:ExpandAll()
    Tree:SetValue("child-value")
    assert(Tree:GetValue() == "child-value", "TreeView selection failed")

    local Log = Section:AddLog({ Title = "Log", MaxEntries = 10 })
    Log:Append("Started", "Success")
    Log:Append("Working", "Info")
    Log:SetMaxEntries(10)
    assert(#Log:GetEntries() == 2, "Log entries were lost while changing MaxEntries")

    local Rich = Section:AddRichText({
        Title = "Info",
        Content = "<b>Rich text</b> smoke test",
    })
    Rich:SetContent("<i>Updated</i>")

    -- Context menus and command registry.
    local contextMenu = Window:ShowContextMenu({
        { Header = "Test menu" },
        { Title = "Action", Callback = function() end },
        { Divider = true },
        { Title = "Close", Callback = function() end },
    }, Vector2.new(20, 20))
    assert(contextMenu and contextMenu.Frame, "Context menu construction failed")
    contextMenu:Destroy()

    local commandRuns = 0
    local command = Window:RegisterCommand({
        Name = "Smoke command",
        Description = "Run a test callback",
        Category = "Tests",
        Callback = function() commandRuns += 1 end,
    })
    assert(command ~= nil, "Command registration failed")
    local commandOk = Window:ExecuteCommand("Smoke command")
    assert(commandOk and commandRuns == 1, "Command execution failed")
    command:Destroy()

    local palette = Window:OpenCommandPalette()
    assert(palette ~= nil, "Command palette failed to open")
    Window:CloseCommandPalette()
    assert(Window._CommandPalette == nil, "Command palette failed to close")

    -- Validation, localization and custom components.
    local valid = Uranium.Validation.Number("15", 0, 20)
    assert(valid, "Validation.Number failed")
    Uranium:RegisterLocale("smoke", { greeting = "Ready" })
    Uranium:SetLocale("smoke")
    assert(Uranium:T("greeting") == "Ready", "Localization failed")

    local componentRegistered = Uranium:RegisterComponent("SmokeCustom", function(context, config)
        local button = context.Create("TextButton", {
            Parent = context.Parent,
            Size = UDim2.new(1, 0, 0, 30),
            Text = config.Title or "Custom",
        })
        local control = { Type = "SmokeCustom" }
        return { Frame = button, Control = control, SearchText = config.Title }
    end)
    assert(componentRegistered, "Custom component registration failed")
    local custom = Section:AddCustom("SmokeCustom", { Title = "Custom action" })
    assert(custom ~= nil, "Custom component creation failed")
    custom:Destroy()
    Uranium:UnregisterComponent("SmokeCustom")

    local pluginOk = Window:LoadPlugin("SmokePlugin", {
        Init = function(_, context)
            context.On("SmokeEvent", function() end)
            return function() pluginCleaned = true end
        end,
    })
    assert(pluginOk, "Local plugin load failed")
    Uranium:Emit("SmokeEvent")

    -- SaveManager v3: flags, TreeView scalar selection and migrations.
    SaveManager:SetLibrary(Uranium)
    local exported = SaveManager:ExportJSON()
    local imported, importMessage = SaveManager:ImportJSON(exported)
    assert(imported, "SaveManager round-trip failed: " .. tostring(importMessage))
    local migrated, payload, migrationCount = SaveManager:MigratePayload({
        version = 1,
        flags = {},
        settings = { LegacyFlag = { type = "Toggle", value = true } },
    })
    assert(migrated and payload.version == 3 and migrationCount == 2, "Config migration failed")
    local compared, diff = SaveManager:CompareJSON(exported, exported)
    assert(compared and #diff.Added == 0 and #diff.Changed == 0 and #diff.Removed == 0, "Config comparison failed")

    local notification = Uranium:Notify({
        Title = "Persistent test",
        Content = "Notification API test",
        Persistent = true,
        Actions = { { Title = "Dismiss", Callback = function(handle) handle:Dismiss() end } },
    })
    assert(notification and notification.Dismiss, "Notification handle missing")
    assert(notification.Frame and notification.Frame:IsA("CanvasGroup"), "Notification should fade as one CanvasGroup")
    assert(notification.Frame:FindFirstChild("ToastBorder") ~= nil, "Notification border frame is missing")
    assert(notification.Frame:FindFirstChild("ToastBorder"):FindFirstChild("ToastSurface") ~= nil, "Notification surface frame is missing")
    assert(notification.Frame:FindFirstChildOfClass("UIStroke") == nil, "Notification CanvasGroup should not use UIStroke")
    notification:Update("Updated notification")
    notification:SetProgress(0.5)
    notification:Dismiss()

    local diagnostics = Uranium:GetDiagnostics(Window)
    local performance = Uranium:GetPerformanceStats()
    assert(diagnostics.Components > 0, "Diagnostics did not count components")
    assert(performance.CallbackCalls > 0, "Performance stats did not count callbacks")

end, function(message)
    if debug and debug.traceback then return debug.traceback(tostring(message), 2) end
    return tostring(message)
end)

if Window then
    local unloadOk, unloadError = pcall(function() Window:Unload() end)
    if not unloadOk and ok then
        ok, failure = false, unloadError
    elseif ok and not pluginCleaned then
        ok, failure = false, "Window unload did not execute plugin cleanup"
    end
end

if not ok then
    error("[Uranium Smoke Test] FAILED:\n" .. tostring(failure))
end

print("[Uranium] Script Toolkit smoke test passed")
