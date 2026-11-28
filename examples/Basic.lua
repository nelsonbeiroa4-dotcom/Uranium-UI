-- URANIUM UI | Premium dashboard preview
-- Paste/run in Potassium, Solara, Xeno, or another executor that supports
-- loadstring and game:HttpGet. Re-run this latest example to see all controls.

local Uranium = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/nelsonbeiroa4-dotcom/Uranium-UI/main/src/Uranium.lua"
))()

local Window = Uranium:CreateWindow({
    Brand = "Uranium",
    BrandSubtitle = "SCRIPT INTERFACE",
    Title = "Overview",
    Accent = Color3.fromRGB(177, 255, 67),
    Size = UDim2.fromOffset(940, 590),
    FooterTitle = "NelJBL",
    FooterSubtitle = "Ready to execute",
})

-- OVERVIEW
local Overview = Window:CreateTab({ Name = "Overview", Icon = "layout-dashboard" })

local Welcome = Overview:CreateSection("Welcome")
Welcome:CreateParagraph({
    Title = "Uranium UI",
    Content = "Premium script interface. This preview demonstrates the current components and tab system.",
})
Welcome:CreateButton({
    Name = "Run test action",
    Callback = function()
        print("[Uranium] Button pressed")
    end,
})
Welcome:CreateToggle({
    Name = "Enable example feature",
    Default = true,
    Callback = function(enabled)
        print("[Uranium] Feature:", enabled)
    end,
})
Welcome:CreateSlider({
    Name = "Intensity",
    Min = 0,
    Max = 100,
    Default = 42,
    Step = 1,
    Callback = function(value)
        print("[Uranium] Intensity:", value)
    end,
})

local Preferences = Overview:CreateSection("Preferences")
Preferences:CreateInput({
    Name = "Custom value",
    Placeholder = "Type something...",
    Callback = function(value)
        print("[Uranium] Input:", value)
    end,
})
Preferences:CreateLabel({
    Name = "Status",
    Text = "All systems operational",
})

-- PLAYER
local PlayerTab = Window:CreateTab({ Name = "Player", Icon = "user-round" })
local Movement = PlayerTab:CreateSection("Movement")
Movement:CreateSlider({
    Name = "Walk speed",
    Min = 16,
    Max = 150,
    Default = 16,
    Callback = function(value)
        local character = game:GetService("Players").LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid.WalkSpeed = value end
    end,
})
Movement:CreateSlider({
    Name = "Jump power",
    Min = 50,
    Max = 200,
    Default = 50,
    Callback = function(value)
        local character = game:GetService("Players").LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid.UseJumpPower = true; humanoid.JumpPower = value end
    end,
})

-- SETTINGS
local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
local Interface = Settings:CreateSection("Interface")
Interface:CreateParagraph({
    Title = "Customization",
    Content = "Change the accent and theme in CreateWindow(). The navigation rail and top bar are intentionally fixed.",
})
Interface:CreateButton({
    Name = "Close Uranium",
    Callback = function()
        Window:Destroy()
    end,
})

