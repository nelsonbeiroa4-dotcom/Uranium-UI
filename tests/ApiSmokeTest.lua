--[[
    Uranium UI v2.6.0 - API smoke test
    Run this manually in a Roblox client/executor after reviewing the source.
    This checks the public API and lifecycle; it is not a substitute for visual testing.
]]

local source = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/feature/core-api-upgrade/src/Uranium.lua"
local Uranium = loadstring(game:HttpGet(source))()

local Window = Uranium:CreateWindow({
    Title = "Uranium API Smoke Test",
    Debug = true,
    Responsive = true,
})

local Tab = Window:CreateTab({ Name = "SmokeTest", Title = "API Smoke Test" })
local Section = Tab:AddSection({ Title = "Controls", Side = "Full" })

local changed = false
local Toggle = Section:AddToggle({
    Title = "Test Toggle",
    Default = false,
    Flag = "SmokeToggle",
})
Toggle:OnChanged(function(value)
    changed = value == true
end)
Toggle:SetValue(true)
assert(Toggle:GetValue() == true, "Toggle SetValue/GetValue failed")
assert(changed, "Toggle OnChanged did not fire")
assert(Uranium.StateManager:Get("SmokeToggle") == true, "StateManager did not sync Toggle")

local TextArea = Section:AddTextArea({
    Title = "Notes",
    Default = "hello",
    MaxCharacters = 20,
    Flag = "SmokeNotes",
})
TextArea:SetValue("updated", true)
assert(TextArea:GetValue() == "updated", "TextArea value failed")

local Numeric = Section:AddNumericInput({
    Title = "Amount",
    Min = 0,
    Max = 100,
    Step = 5,
    Default = 10,
    Flag = "SmokeAmount",
})
Numeric:SetValue(25, true)
assert(Numeric:GetValue() == 25, "NumericInput value failed")

local Dropdown = Section:AddDropdown({
    Title = "Choice",
    Values = { "A", "B" },
    Default = "A",
    Flag = "SmokeChoice",
})
Dropdown:SetValue("B", true)
assert(Dropdown:GetValue() == "B", "Dropdown value failed")

local Image = Section:AddImage({
    Title = "Image",
    Image = "rbxassetid://86109037385872",
    Height = 48,
    AspectRatio = 1,
})
assert(Image:GetImage() == "rbxassetid://86109037385872", "Image component failed")

local Foldout = Section:AddCollapsible({ Title = "Foldout", DefaultExpanded = false })
Foldout:AddLabel("Nested label")
Foldout:AddButton({ Title = "Nested button", Callback = function() end })
Foldout:SetExpanded(true)
assert(Foldout.Expanded == true, "Collapsible expansion failed")

local dialog = Window:CreateDialog({
    Title = "Smoke Test",
    Description = "Dialog construction test",
})
assert(dialog and dialog.Frame and dialog.Content, "Dialog construction failed")
dialog:Close("test")

local visible = Toggle:SetVisible(false)
assert(Toggle:GetVisible() == false, "Component visibility failed")
Toggle:SetVisible(true)
Toggle:SetDisabled(true)
assert(Toggle:GetDisabled() == true, "Component disabled state failed")
Toggle:SetDisabled(false)

local removed = false
local removeConnection = TextArea:OnDestroy(function() removed = true end)
TextArea:Destroy()
assert(removed, "Component OnDestroy did not fire")
if removeConnection then removeConnection:Disconnect() end
assert(Uranium.StateManager:Get("SmokeNotes") == nil, "Destroyed control flag was not unregistered")

local unloaded = false
Window:OnUnload(function() unloaded = true end)
Window:Unload()
assert(unloaded, "Window OnUnload did not fire")

print("[Uranium] API smoke test passed")
