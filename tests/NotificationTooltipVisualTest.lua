--[[
    Uranium UI - Notification & Tooltip Visual QA
    This script loads the proposed bug-fix branch directly.
    Run it in a Roblox client/executor to visually verify:
      1. Toast background, icon and text fade together.
      2. Tooltips stay inside the Uranium window and flip sides near edges.

    This is a visual regression test, not a syntax/runtime certification.
]]

local repo = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/fix/notification-tooltip-overflow/src/"
-- Cache-bust raw GitHub so the test always loads the newest branch source.
local source = game:HttpGet(repo .. "Uranium.lua?v=" .. tostring(os.time()))
local chunk, compileError = loadstring(source)
assert(chunk, compileError or "Could not compile Uranium.lua")

local Uranium = chunk()
local Window = Uranium:CreateWindow({
    Title = "Uranium UI - Visual QA",
    Size = UDim2.fromOffset(900, 565),
    ToggleKey = Enum.KeyCode.RightControl,
    Responsive = true,
    Debug = true,
})

local Tab = Window:CreateTab({
    Name = "VisualQA",
    Title = "Visual QA",
    Icon = "bug",
})

local TooltipSection = Tab:AddSection({
    Title = "Tooltip boundary tests",
    Subtitle = "Hover the controls near the top and bottom of this section",
    Side = "Left",
})

TooltipSection:AddToggle({
    Title = "Top edge - requested Top",
    Description = "Near the top: tooltip should flip below when necessary",
    Default = false,
    Tooltip = {
        Text = "Top edge test: this tooltip must remain inside the window.",
        Position = "Top",
        Delay = 0.15,
    },
})

TooltipSection:AddTextArea({
    Title = "Notes",
    Description = "Hover the field itself, not just its section.",
    Placeholder = "Write a note...",
    Default = "Example notes",
    Tooltip = {
        Text = "Saved in the current config",
        FollowCursor = true,
        Position = "Cursor",
        Delay = 0.15,
    },
})

for index = 1, 5 do
    TooltipSection:AddLabel("Spacing row " .. tostring(index) .. " - tooltip layout test")
end

TooltipSection:AddToggle({
    Title = "Lower edge - requested Bottom",
    Description = "Near the lower part: tooltip should flip above when necessary",
    Default = false,
    Tooltip = {
        Text = "Lower edge test: this tooltip must remain inside the window.",
        Position = "Bottom",
        Delay = 0.15,
    },
})

TooltipSection:AddToggle({
    Title = "Horizontal edge - requested Left",
    Default = false,
    Tooltip = {
        Text = "Left placement test. It should be clamped inside the window.",
        Position = "Left",
        Delay = 0.15,
    },
})

local NotificationSection = Tab:AddSection({
    Title = "Notification fade tests",
    Subtitle = "Press the button to show several toasts with different durations",
    Side = "Right",
})

NotificationSection:AddButton({
    Title = "Show notification fade tests",
    Icon = "bell",
    Callback = function()
        Uranium:Notify({
            Title = "Short notification",
            Content = "This toast should fade completely, including its text.",
            Type = "Success",
            Duration = 1.5,
        })

        Uranium:Notify({
            Title = "Medium notification",
            Content = "Watch the card, icon and both text lines disappear together.",
            Type = "Info",
            Duration = 3,
        })

        Uranium:Notify({
            Title = "Long warning",
            Content = "This one remains visible longer so you can compare the fade.",
            Type = "Warning",
            Duration = 5,
        })
    end,
})

NotificationSection:AddButton({
    Title = "Show persistent notification",
    Icon = "pin",
    Callback = function()
        local handle = Uranium:Notify({
            Title = "Persistent notification",
            Content = "This stays until you dismiss it.",
            Type = "Info",
            Persistent = true,
            Actions = {
                {
                    Title = "Dismiss",
                    Primary = true,
                    Callback = function(notification)
                        notification:Dismiss()
                    end,
                },
            },
        })
        assert(handle, "Persistent notification could not be created")
    end,
})

NotificationSection:AddButton({
    Title = "Dismiss all notifications",
    Icon = "x-circle",
    Callback = function()
        Uranium:DismissAllNotifications()
    end,
})

Uranium:Notify({
    Title = "Visual QA ready",
    Content = "Hover the tooltip test controls, then run the notification tests.",
    Type = "Success",
    Duration = 4,
})

print("[Uranium] Notification & Tooltip Visual QA loaded")
print("[Uranium] Notification border is a child Frame inside CanvasGroup; no UIStroke is used for toast outlines.")
print("[Uranium] RightControl hides/shows the window")
