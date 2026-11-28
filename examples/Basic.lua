-- Uranium UI - executor preview
-- Paste into Potassium / Solara / Xeno (executor must support loadstring + game:HttpGet).

local Uranium = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/Uranium.lua"
))()

local Window = Uranium:CreateWindow({
    Brand = "Uranium",
    BrandSubtitle = "SCRIPT INTERFACE",
    Title = "Overview",
    Accent = Color3.fromRGB(177, 255, 67),
    Size = UDim2.fromOffset(940, 590),
    FooterTitle = "Uranium User",
    FooterSubtitle = "Premium interface",
})

local Overview = Window:CreateTab({ Name = "Overview", Icon = "layout-dashboard" })
local Main = Overview:CreateSection("Welcome")

Main:CreateParagraph({
    Title = "Uranium UI",
    Content = "A premium interface foundation for your Roblox scripts. Use the controls below to test the library.",
})

Main:CreateButton({
    Name = "Run test action",
    Callback = function()
        print("Uranium UI is working")
    end,
})

Main:CreateToggle({
    Name = "Enable example feature",
    Default = true,
    Callback = function(value)
        print("Feature enabled:", value)
    end,
})

Main:CreateSlider({
    Name = "Example intensity",
    Min = 0,
    Max = 100,
    Default = 42,
    Callback = function(value)
        print("Intensity:", value)
    end,
})

local Preferences = Overview:CreateSection("Preferences")
Preferences:CreateInput({
    Name = "Custom value",
    Placeholder = "Type something...",
    Callback = function(value)
        print("Input:", value)
    end,
})

Preferences:CreateLabel({
    Name = "Status",
    Text = "●  All systems operational",
})

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
local SettingsSection = Settings:CreateSection("Interface")
SettingsSection:CreateParagraph({
    Title = "Appearance",
    Content = "The accent color and theme can be configured in CreateWindow().",
})
SettingsSection:CreateButton({
    Name = "Close interface",
    Callback = function()
        Window:Destroy()
    end,
})
