-- Uranium UI example
local Uranium = require(path.to.Uranium) -- replace with your loader

local Window = Uranium:CreateWindow({
    Brand = "Uranium",
    BrandSubtitle = "SCRIPT INTERFACE",
    Title = "Dashboard",
    Accent = Color3.fromRGB(177, 255, 67),
    Size = UDim2.fromOffset(940, 590),
    Icons = {
        ["layout-dashboard"] = "rbxassetid://0", -- replace with your uploaded Lucide icon
        ["settings"] = "rbxassetid://0",
    },
})

local Overview = Window:CreateTab({ Name = "Overview", Icon = "layout-dashboard" })
local Main = Overview:CreateSection("Main")
Main:CreateParagraph({
    Title = "Welcome back",
    Content = "Your script interface is ready. Add your own controls to each section.",
})
Main:CreateButton({
    Name = "Test button",
    Callback = function()
        print("Uranium is working")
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
        print(value)
    end,
})
