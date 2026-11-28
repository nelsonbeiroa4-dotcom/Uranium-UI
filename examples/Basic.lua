-- URANIUM UI | Premium dashboard preview
-- Paste into Potassium, Solara, Xeno or another executor with loadstring + game:HttpGet.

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

local Overview = Window:CreateTab({ Name = "Overview", Icon = "layout-dashboard" })

-- First row: metric cards, matching the reference dashboard hierarchy.
local Metrics = Overview:CreateGrid({ Columns = 3, CellHeight = 145, Gap = 12 })
Metrics:CreateMetricCard({
    Title = "Active features", Value = "12", Trend = "+3 this session",
    Description = "Features currently enabled", Icon = "activity",
})
Metrics:CreateMetricCard({
    Title = "Players nearby", Value = "8", Trend = "All systems normal",
    Description = "Players in this server", Icon = "users",
})
Metrics:CreateMetricCard({
    Title = "Session time", Value = "24m", Trend = "Live session",
    Description = "Time since interface opened", Icon = "activity",
})

-- Second row: visual panels, also responsive to the available tab width.
local Panels = Overview:CreateGrid({ Columns = 2, CellHeight = 220, Gap = 12 })
Panels:CreateCard({
    Title = "Activity overview",
    Icon = "chart-line",
    Build = function(card, T)
        local chart = Instance.new("Frame")
        chart.BackgroundTransparency = 1
        chart.Position = UDim2.fromOffset(14, 78)
        chart.Size = UDim2.new(1, -28, 1, -92)
        chart.Parent = card
        local bars = { 34, 57, 43, 76, 62, 92, 70, 100, 82, 94 }
        for i, height in ipairs(bars) do
            local bar = Instance.new("Frame")
            bar.AnchorPoint = Vector2.new(0, 1)
            bar.Position = UDim2.new((i - 1) / #bars, 0, 1, 0)
            bar.Size = UDim2.new(1 / #bars, -5, height / 110, 0)
            bar.BackgroundColor3 = T.Accent
            bar.BorderSizePixel = 0
            bar.Parent = chart
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 4)
            corner.Parent = bar
        end
        local baseline = Instance.new("Frame")
        baseline.BackgroundColor3 = T.Border
        baseline.BorderSizePixel = 0
        baseline.Position = UDim2.new(0, 0, 1, 1)
        baseline.Size = UDim2.new(1, 0, 0, 1)
        baseline.Parent = chart
    end,
})
Panels:CreateCard({
    Title = "Feature distribution",
    Icon = "chart-pie",
    Build = function(card, T)
        local rows = {
            { "Movement", "45%", Color3.fromRGB(177, 255, 67) },
            { "Visuals", "35%", Color3.fromRGB(125, 185, 57) },
            { "Utility", "20%", Color3.fromRGB(87, 111, 63) },
        }
        for i, item in ipairs(rows) do
            local row = Instance.new("Frame")
            row.BackgroundTransparency = 1
            row.Position = UDim2.fromOffset(14, 82 + (i - 1) * 38)
            row.Size = UDim2.new(1, -28, 0, 27)
            row.Parent = card
            local dot = Instance.new("Frame")
            dot.BackgroundColor3 = item[3]
            dot.BorderSizePixel = 0
            dot.Position = UDim2.fromOffset(0, 7)
            dot.Size = UDim2.fromOffset(9, 9)
            dot.Parent = row
            local dotCorner = Instance.new("UICorner")
            dotCorner.CornerRadius = UDim.new(1, 0)
            dotCorner.Parent = dot
            local name = Instance.new("TextLabel")
            name.BackgroundTransparency = 1
            name.Position = UDim2.fromOffset(18, 0)
            name.Size = UDim2.new(1, -65, 1, 0)
            name.Font = Enum.Font.Gotham
            name.Text = item[1]
            name.TextColor3 = T.Muted
            name.TextSize = 11
            name.TextXAlignment = Enum.TextXAlignment.Left
            name.Parent = row
            local percent = Instance.new("TextLabel")
            percent.BackgroundTransparency = 1
            percent.AnchorPoint = Vector2.new(1, 0)
            percent.Position = UDim2.new(1, 0, 0, 0)
            percent.Size = UDim2.fromOffset(45, 27)
            percent.Font = Enum.Font.GothamSemibold
            percent.Text = item[2]
            percent.TextColor3 = T.Text
            percent.TextSize = 11
            percent.TextXAlignment = Enum.TextXAlignment.Right
            percent.Parent = row
        end
    end,
})

-- Additional script controls live on their own tabs.
local PlayerTab = Window:CreateTab({ Name = "Player", Icon = "user-round" })
local Movement = PlayerTab:CreateSection("Movement")
Movement:CreateSlider({
    Name = "Walk speed", Min = 16, Max = 150, Default = 16,
    Callback = function(value)
        local character = game:GetService("Players").LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid.WalkSpeed = value end
    end,
})
Movement:CreateSlider({
    Name = "Jump power", Min = 50, Max = 200, Default = 50,
    Callback = function(value)
        local character = game:GetService("Players").LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid.UseJumpPower = true; humanoid.JumpPower = value end
    end,
})

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
local Interface = Settings:CreateSection("Interface")
Interface:CreateToggle({
    Name = "Example setting", Default = true,
    Callback = function(value) print("Setting:", value) end,
})
Interface:CreateInput({
    Name = "Custom value", Placeholder = "Type something...",
    Callback = function(value) print("Input:", value) end,
})
Interface:CreateButton({
    Name = "Close Uranium",
    Callback = function() Window:Destroy() end,
})
