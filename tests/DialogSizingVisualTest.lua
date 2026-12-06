--[[
    Uranium UI - Dialog Auto-Sizing Visual QA
    Loads the dialog sizing feature branch and opens short, medium and long dialogs.
    Run in a Roblox client/executor. Compare the panel dimensions and confirm that
    Continue / Cancel remain aligned and readable in each case.
]]

local repo = "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/feature/dialog-auto-sizing/src/"
local source = game:HttpGet(repo .. "Uranium.lua?v=" .. tostring(os.time()))
local chunk, compileError = loadstring(source)
assert(chunk, compileError or "Could not compile Uranium.lua")

local Uranium = chunk()
local Window = Uranium:CreateWindow({
    Title = "Uranium UI - Dialog Sizing QA",
    Size = UDim2.fromOffset(850, 540),
    ToggleKey = Enum.KeyCode.RightControl,
    Responsive = true,
    Debug = true,
})

local Tab = Window:CreateTab({
    Name = "DialogQA",
    Title = "Dialog QA",
    Icon = "message-square",
})

local Section = Tab:AddSection({
    Title = "Adaptive dialog dimensions",
    Subtitle = "Open each example and compare the panel size",
    Side = "Left",
})

local function ShowDialog(config, label)
    local dialog = Window:CreateDialog(config)
    task.defer(function()
        if dialog and dialog.Frame then
            print("[Uranium Dialog QA] " .. label .. ": " .. tostring(dialog.Frame.AbsoluteSize))
        end
    end)
end

Section:AddButton({
    Title = "Very short text",
    Callback = function()
        ShowDialog({
            Title = "Quick check",
            Description = "Continue?",
            Buttons = {
                { Title = "Continue", Primary = true },
                { Title = "Cancel" },
            },
        }, "short")
    end,
})

Section:AddButton({
    Title = "Medium text",
    Callback = function()
        ShowDialog({
            Title = "Save changes?",
            Description = "Your edits will be saved to the current configuration.",
            Buttons = {
                { Title = "Continue", Primary = true },
                { Title = "Cancel" },
            },
        }, "medium")
    end,
})

Section:AddButton({
    Title = "Long text",
    Callback = function()
        ShowDialog({
            Title = "Replace this configuration?",
            Description = "This will replace the active configuration with the selected file. Any unsaved changes in the current session may be lost. Make sure you have exported a backup before continuing.",
            Buttons = {
                { Title = "Continue", Primary = true },
                { Title = "Cancel" },
            },
        }, "long")
    end,
})

Section:AddButton({
    Title = "Open repeated dialogs",
    Callback = function()
        -- Rapid calls should replace the previous dialog immediately.
        for index = 1, 5 do
            Window:CreateDialog({
                Title = "Dialog " .. tostring(index),
                Description = "Only the final dialog should remain visible. Earlier dialogs must be removed immediately.",
                Buttons = {
                    { Title = "Continue", Primary = true },
                    { Title = "Cancel" },
                },
            })
        end
    end,
})

Section:AddButton({
    Title = "Open dialogs from two windows",
    Callback = function()
        local secondWindow = Uranium:CreateWindow({
            Title = "Second Window",
            Size = UDim2.fromOffset(520, 360),
            ToggleKey = Enum.KeyCode.RightAlt,
            Responsive = true,
            Debug = true,
        })
        Window:CreateDialog({
            Title = "First window dialog",
            Description = "This dialog must be replaced by the one opened from the second window.",
            Buttons = {
                { Title = "Continue", Primary = true },
                { Title = "Cancel" },
            },
        })
        secondWindow:CreateDialog({
            Title = "Second window dialog",
            Description = "Only this dialog should remain. The first window's dialog must be destroyed.",
            Buttons = {
                { Title = "Continue", Primary = true },
                { Title = "Cancel" },
            },
        })
    end,
})

Section:AddButton({
    Title = "Custom content",
    Callback = function()
        ShowDialog({
            Title = "Configuration details",
            Description = "Review the selected configuration before continuing.",
            Content = function(contentFrame)
                local label = Instance.new("TextLabel")
                label.BackgroundTransparency = 1
                label.Size = UDim2.fromScale(1, 1)
                label.Font = Enum.Font.Roboto
                label.TextSize = 12
                label.TextColor3 = Color3.fromRGB(176, 182, 176)
                label.TextXAlignment = Enum.TextXAlignment.Left
                label.TextYAlignment = Enum.TextYAlignment.Top
                label.Text = "Name: Default\nStatus: Ready"
                label.Parent = contentFrame
            end,
            Buttons = {
                { Title = "Continue", Primary = true },
                { Title = "Cancel" },
            },
        }, "content")
    end,
})

print("[Uranium] Dialog auto-sizing visual QA loaded. RightControl hides/shows the window.")
