--[[
    Uranium Watermark Addon
    Draggable floating status pill synced with Uranium ThemeManager (Blocks game click-through)
]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StatsService = game:GetService("Stats")

local Watermark = {
    Library = nil,
    Visible = true,
    _Root = nil,
    _Connections = {},
}

local function Create(className, props, children)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do inst[k] = v end
    end
    if children then
        for _, child in ipairs(children) do child.Parent = inst end
    end
    return inst
end

local function ApplyIcon(lib, img, iconName, color)
    if not iconName then
        img.Visible = false
        return
    end
    img.ScaleType = Enum.ScaleType.Fit
    if color then img.ImageColor3 = color end

    local data = lib:GetIcon(iconName)
    if type(data) == "string" then
        img.Image = data
        img.ImageRectOffset = Vector2.new(0, 0)
        img.ImageRectSize = Vector2.new(0, 0)
        img.Visible = true
    elseif type(data) == "table" then
        local url = data.Url or data.Image or data.id or data[1]
        if url then
            img.Image = type(url) == "number" and ("rbxassetid://" .. tostring(url)) or url
            img.ImageRectOffset = typeof(data.ImageRectOffset) == "Vector2" and data.ImageRectOffset or Vector2.new(0, 0)
            img.ImageRectSize = typeof(data.ImageRectSize) == "Vector2" and data.ImageRectSize or Vector2.new(0, 0)
            img.Visible = true
        end
    end
end

local function GetPingMs()
    local ok, val = pcall(function()
        return math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
    end)
    return ok and val or 0
end

function Watermark:SetLibrary(lib)
    self.Library = lib
end

function Watermark:Destroy()
    for _, conn in ipairs(self._Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(self._Connections)
    if self._Root and self._Root.Parent then
        self._Root:Destroy()
    end
    self._Root = nil
end

function Watermark:SetVisible(state)
    self.Visible = state == true
    if self._Root then
        self._Root.Visible = self.Visible
    end
end

function Watermark:Create(config)
    config = config or {}
    local lib = self.Library
    assert(lib and lib._ScreenGui, "Call Watermark:SetLibrary(Uranium) after CreateWindow().")

    self:Destroy()

    local title = config.Title or "Uranium"
    local showFps = config.ShowFPS ~= false
    local showPing = config.ShowPing ~= false
    local showTime = config.ShowTime == true
    local customText = config.Text
    local startPos = config.Position or UDim2.fromOffset(18, 18)

    local function Track(conn)
        table.insert(self._Connections, conn)
        return conn
    end

    local root = Create("Frame", {
        Name = "UraniumWatermark",
        BackgroundTransparency = 1,
        Position = startPos,
        Size = UDim2.fromOffset(0, 34),
        AutomaticSize = Enum.AutomaticSize.X,
        Visible = config.Visible ~= false,
        ZIndex = 40,
        Parent = lib._ScreenGui,
    })
    self._Root = root
    self.Visible = root.Visible

    Create("ImageLabel", {
        Name = "Shadow",
        BackgroundTransparency = 1,
        Image = "rbxassetid://6015897843",
        ImageColor3 = Color3.fromRGB(0, 0, 0),
        ImageTransparency = 0.55,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Size = UDim2.new(1, 24, 1, 24),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 40,
        Parent = root,
    })

    -- TextButton sink: absorbe los clics sobre el Watermark para que no pasen al juego
    local surface = Create("TextButton", {
        Name = "Surface",
        BackgroundColor3 = lib.Theme.CardBg,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = "",
        AutoButtonColor = false,
        Active = true,
        Selectable = false,
        ZIndex = 41,
        Parent = root,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(0, 10) }),
        Create("UIPadding", {
            PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 12),
        }),
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local stroke = Create("UIStroke", {
        Color = lib.Theme.CardStroke,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = surface,
    })
    lib:_BindTheme(surface, "BackgroundColor3", "CardBg")
    lib:_BindTheme(stroke, "Color", "CardStroke")

    if config.Logo then
        local logoImg = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(18, 18),
            ImageColor3 = Color3.fromRGB(255, 255, 255),
            LayoutOrder = 1,
            ZIndex = 42,
            Parent = surface,
        }, {
            Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
        })
        ApplyIcon(lib, logoImg, config.Logo, Color3.fromRGB(255, 255, 255))
    else
        local dot = Create("Frame", {
            BackgroundColor3 = lib.Theme.Accent,
            Size = UDim2.fromOffset(8, 8),
            LayoutOrder = 1,
            ZIndex = 42,
            Parent = surface,
        }, {
            Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
        })
        lib:_BindTheme(dot, "BackgroundColor3", "Accent")
    end

    local titleLbl = Create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        FontFace = lib.Fonts.Bold,
        Text = title,
        TextColor3 = lib.Theme.TextPrimary,
        TextSize = 12,
        LayoutOrder = 2,
        ZIndex = 42,
        Parent = surface,
    })
    lib:_BindTheme(titleLbl, "TextColor3", "TextPrimary")

    local sep = Create("Frame", {
        BackgroundColor3 = lib.Theme.ElementStroke,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(1, 14),
        LayoutOrder = 3,
        ZIndex = 42,
        Parent = surface,
    })
    lib:_BindTheme(sep, "BackgroundColor3", "ElementStroke")

    local infoLbl = Create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        FontFace = lib.Fonts.Medium,
        Text = "60 fps  •  0 ms",
        TextColor3 = lib.Theme.TextSecondary,
        TextSize = 12,
        LayoutOrder = 4,
        ZIndex = 42,
        Parent = surface,
    })
    lib:_BindTheme(infoLbl, "TextColor3", "TextSecondary")

    local dragging, dragStart, originPos = false, nil, nil
    surface.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = inp.Position
            originPos = root.Position
        end
    end)

    Track(UserInputService.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local delta = inp.Position - dragStart
            root.Position = UDim2.new(originPos.X.Scale, originPos.X.Offset + delta.X, originPos.Y.Scale, originPos.Y.Offset + delta.Y)
        end
    end))

    Track(UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    local frameCount = 0
    local elapsed = 0
    Track(RunService.RenderStepped:Connect(function(dt)
        if not root.Visible then return end
        frameCount += 1
        elapsed += dt
        if elapsed >= 0.5 then
            local fps = math.floor((frameCount / elapsed) + 0.5)
            frameCount = 0
            elapsed = 0

            if customText then
                infoLbl.Text = customText
            else
                local parts = {}
                if showFps then table.insert(parts, tostring(fps) .. " fps") end
                if showPing then table.insert(parts, tostring(GetPingMs()) .. " ms") end
                if showTime then table.insert(parts, os.date("%H:%M:%S")) end
                infoLbl.Text = table.concat(parts, "  •  ")
            end
        end
    end))

    Track(lib._ScreenGui.Destroying:Connect(function()
        self:Destroy()
    end))

    function Watermark:SetText(txt)
        customText = txt
        if txt then infoLbl.Text = txt end
    end

    return self
end

return Watermark
