-- Uranium UI - Executor example
-- Compatible pattern for executors that support loadstring + game:HttpGet.
-- Paste/run this whole script in your executor (Potassium, Solara, Xeno, etc.).

local Uranium = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/Uranium.lua"
))()

local Window = Uranium:CreateWindow({
    Brand = "Uranium",
    BrandSubtitle = "SCRIPT INTERFACE",
    Title = "Dashboard",
    Accent = Color3.fromRGB(177, 255, 67),
    Size = UDim2.fromOffset(940, 590),
})

local Overview = Window:CreateTab({ Name = "Overview", Icon = "layout-dashboard" })
local Main = Overview:CreateSection("Main")

Main:CreateParagraph({
    Title = "Welcome back",
    Content = "Uranium UI loaded successfully. Add your script controls to this section.",
})

Main:CreateButton({
    Name = "Test button",
    Callback = function()
        print("Uranium UI is working")
    end,
})

Main:CreateToggle({
    Name = "Example toggle",
    Default = true,
    Callback = function(value)
        print("Toggle:", value)
    end,
})

Main:CreateSlider({
    Name = "Example slider",
    Min = 0,
    Max = 100,
    Default = 35,
    Callback = function(value)
        print("Slider:", value)
    end,
})

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
local Preferences = Settings:CreateSection("Preferences")

Preferences:CreateInput({
    Name = "Custom text",
    Placeholder = "Type something...",
    Callback = function(value)
        print("Input:", value)
    end,
})
