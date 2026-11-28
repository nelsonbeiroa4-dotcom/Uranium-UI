-- URANIUM UI | Premium dashboard preview
-- Run in Potassium, Solara, Xeno or another executor supporting loadstring + game:HttpGet.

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

-- Build dashboard cards directly in the tab page. This example intentionally
-- does not call Tab:CreateGrid, so it also works with older cached library copies.
local function createGrid(tab, columns, cellHeight, gap)
    local holder = Instance.new("Frame")
    holder.Name = "DashboardGrid"
    holder.BackgroundTransparency = 1
    holder.Size = UDim2.new(1, 0, 0, cellHeight)
    holder.Parent = tab.Page

    local layout = Instance.new("UIGridLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.CellPadding = UDim2.fromOffset(gap, gap)
    layout.CellSize = UDim2.new(1 / columns, -gap * (columns - 1) / columns, 0, cellHeight)
    layout.Parent = holder

    local function updateSize()
        holder.Size = UDim2.new(1, 0, 0, layout.AbsoluteContentSize.Y)
    end
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateSize)
    task.defer(updateSize)
    return holder
end

local function makeCard(parent, title, iconName, value, detail, order)
    local card = Instance.new("Frame")
    card.Name = title:gsub("%s+", "")
    card.LayoutOrder = order or 1
    card.BackgroundColor3 = Color3.fromRGB(27, 28, 28)
    card.BorderSizePixel = 0
    card.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 13)
    corner.Parent = card

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(49, 51, 49)
    stroke.Transparency = 0.48
    stroke.Parent = card

    local iconBack = Instance.new("Frame")
    iconBack.BackgroundColor3 = Color3.fromRGB(43, 46, 41)
    iconBack.Position = UDim2.fromOffset(13, 13)
    iconBack.Size = UDim2.fromOffset(30, 30)
    iconBack.BorderSizePixel = 0
    iconBack.Parent = card
    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(0, 9)
    iconCorner.Parent = iconBack

    local iconIds = {
        ["activity"] = "rbxassetid://10709752035",
        ["users"] = "rbxassetid://10747373426",
        ["chart-line"] = "rbxassetid://10723426393",
        ["chart-pie"] = "rbxassetid://10734921727",
    }
    local iconImage = Instance.new("ImageLabel")
    iconImage.BackgroundTransparency = 1
    iconImage.Image = iconIds[iconName] or ""
    iconImage.ImageColor3 = Color3.fromRGB(246, 247, 243)
    iconImage.Size = UDim2.fromOffset(16, 16)
    iconImage.Position = UDim2.fromOffset(7, 7)
    iconImage.Parent = iconBack

    local heading = Instance.new("TextLabel")
    heading.BackgroundTransparency = 1
    heading.Position = UDim2.fromOffset(13, 53)
    heading.Size = UDim2.new(1, -26, 0, 18)
    heading.Font = Enum.Font.GothamMedium
    heading.Text = title
    heading.TextColor3 = Color3.fromRGB(151, 155, 148)
    heading.TextSize = 11
    heading.TextXAlignment = Enum.TextXAlignment.Left
    heading.Parent = card

    local mainValue = Instance.new("TextLabel")
    mainValue.BackgroundTransparency = 1
    mainValue.Position = UDim2.fromOffset(13, 76)
    mainValue.Size = UDim2.new(1, -26, 0, 34)
    mainValue.Font = Enum.Font.GothamBold
    mainValue.Text = value
    mainValue.TextColor3 = Color3.fromRGB(246, 247, 243)
    mainValue.TextSize = 25
    mainValue.TextXAlignment = Enum.TextXAlignment.Left
    mainValue.Parent = card

    local sub = Instance.new("TextLabel")
    sub.BackgroundTransparency = 1
    sub.Position = UDim2.fromOffset(13, 111)
    sub.Size = UDim2.new(1, -26, 0, 18)
    sub.Font = Enum.Font.Gotham
    sub.Text = detail
    sub.TextColor3 = Color3.fromRGB(177, 255, 67)
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = card
    return card
end

-- Three compact metric cards, like the top row in the reference image.
local metrics = createGrid(Overview, 3, 145, 12)
makeCard(metrics, "Active features", "activity", "12", "+3 this session", 1)
makeCard(metrics, "Players nearby", "users", tostring(#game:GetService("Players"):GetPlayers()), "Players in this server", 2)
makeCard(metrics, "Session status", "activity", "Live", "All systems operational", 3)

-- Two larger panels under the metrics.
local panels = createGrid(Overview, 2, 220, 12)
makeCard(panels, "Activity overview", "chart-line", " ", "Session activity", 1)
makeCard(panels, "Feature distribution", "chart-pie", " ", "Movement 45%   Visuals 35%   Utility 20%", 2)

-- Player tab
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

-- Settings tab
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
