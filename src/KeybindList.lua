--[[
    Uranium KeybindList / Active Modules HUD
    Floating draggable list showing live active modules & keybinds (Blocks game click-through)
]]

local UserInputService = game:GetService("UserInputService")

local KeybindList = {
    Library = nil,
    Window = nil,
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

local function FormatKey(key)
    if not key then return nil end
    if typeof(key) == "EnumItem" then
        local map = {
            RightControl = "RCtrl", LeftControl = "LCtrl",
            RightShift = "RShift", LeftShift = "LShift",
            RightAlt = "RAlt", LeftAlt = "LAlt",
            MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3",
        }
        return map[key.Name] or key.Name
    end
    return tostring(key)
end

function KeybindList:SetLibrary(lib, win)
    self.Library = lib
    self.Window = win
end

function KeybindList:Destroy()
    for _, conn in ipairs(self._Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(self._Connections)
    if self._Root and self._Root.Parent then
        self._Root:Destroy()
    end
    self._Root = nil
end

function KeybindList:SetVisible(state)
    self.Visible = state == true
    if self._Root then
        self._Root.Visible = self.Visible
    end
end

function KeybindList:Create(config)
    config = config or {}
    local lib = self.Library
    local win = self.Window
    assert(lib and win and lib._ScreenGui, "Call KeybindList:SetLibrary(Uranium, Window) after CreateWindow().")

    self:Destroy()

    local title = config.Title or "Active Modules"
    local startPos = config.Position or UDim2.fromOffset(18, 64)

    local function Track(conn)
        table.insert(self._Connections, conn)
        return conn
    end

    local root = Create("Frame", {
        Name = "UraniumKeybindList",
        BackgroundTransparency = 1,
        Position = startPos,
        Size = UDim2.new(0, 210, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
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

    -- TextButton sink: absorbe los clics sobre la lista para que no pasen al juego
    local surface = Create("TextButton", {
        Name = "Surface",
        BackgroundColor3 = lib.Theme.CardBg,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = "",
        AutoButtonColor = false,
        Active = true,
        Selectable = false,
        ZIndex = 41,
        Parent = root,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(0, 12) }),
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 10),
            PaddingBottom = UDim.new(0, 10),
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12),
        }),
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 6),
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

    local header = Create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 20),
        LayoutOrder = 1,
        ZIndex = 42,
        Parent = surface,
    })

    local titleLbl = Create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -36, 1, 0),
        FontFace = lib.Fonts.Bold,
        Text = title,
        TextColor3 = lib.Theme.TextPrimary,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 42,
        Parent = header,
    })
    lib:_BindTheme(titleLbl, "TextColor3", "TextPrimary")

    local countBadge = Create("TextLabel", {
        BackgroundColor3 = lib.Theme.ElementBg,
        Position = UDim2.new(1, -30, 0.5, -9),
        Size = UDim2.fromOffset(30, 18),
        FontFace = lib.Fonts.Bold,
        Text = "0",
        TextColor3 = lib.Theme.Accent,
        TextSize = 11,
        ZIndex = 42,
        Parent = header,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(0, 6) }),
    })
    lib:_BindTheme(countBadge, "BackgroundColor3", "ElementBg")
    lib:_BindTheme(countBadge, "TextColor3", "Accent")

    local div = Create("Frame", {
        BackgroundColor3 = lib.Theme.CardStroke,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 1),
        LayoutOrder = 2,
        ZIndex = 42,
        Parent = surface,
    })
    lib:_BindTheme(div, "BackgroundColor3", "CardStroke")

    local listHolder = Create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 3,
        ZIndex = 42,
        Parent = surface,
    }, {
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 4),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local rows = {}

    local function FindKeybindForToggle(toggleObj)
        for flag, obj in pairs(lib.Flags) do
            if obj == toggleObj then
                local kb = lib.Flags[flag .. "_Keybind"]
                if kb and kb.Value then
                    return FormatKey(kb.Value)
                end
            end
        end
        return nil
    end

    local function Rebuild()
        for _, r in ipairs(rows) do r:Destroy() end
        table.clear(rows)

        local activeCount = 0
        for _, mod in ipairs(win._Modules) do
            if mod.Toggle:GetValue() then
                activeCount += 1
                local keyTxt = FindKeybindForToggle(mod.Toggle)

                local row = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 18),
                    ZIndex = 43,
                    Parent = listHolder,
                })

                local dot = Create("Frame", {
                    BackgroundColor3 = lib.Theme.Accent,
                    Position = UDim2.new(0, 0, 0.5, -3),
                    Size = UDim2.fromOffset(6, 6),
                    ZIndex = 43,
                    Parent = row,
                }, {
                    Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
                })
                lib:_BindTheme(dot, "BackgroundColor3", "Accent")

                local nameLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, keyTxt and -56 or -12, 1, 0),
                    FontFace = lib.Fonts.Medium,
                    Text = mod.Name,
                    TextColor3 = lib.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 43,
                    Parent = row,
                })
                lib:_BindTheme(nameLbl, "TextColor3", "TextSecondary")

                if keyTxt then
                    local kLbl = Create("TextLabel", {
                        BackgroundColor3 = lib.Theme.InputBg,
                        Position = UDim2.new(1, -40, 0.5, -8),
                        Size = UDim2.fromOffset(40, 16),
                        FontFace = lib.Fonts.Bold,
                        Text = keyTxt,
                        TextColor3 = lib.Theme.Accent,
                        TextSize = 10,
                        ZIndex = 43,
                        Parent = row,
                    }, {
                        Create("UICorner", { CornerRadius = UDim.new(0, 4) }),
                    })
                    lib:_BindTheme(kLbl, "BackgroundColor3", "InputBg")
                    lib:_BindTheme(kLbl, "TextColor3", "Accent")
                end

                table.insert(rows, row)
            end
        end

        if activeCount == 0 then
            local empty = Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 18),
                FontFace = lib.Fonts.Regular,
                Text = "No active modules",
                TextColor3 = lib.Theme.TextMuted,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 43,
                Parent = listHolder,
            })
            lib:_BindTheme(empty, "TextColor3", "TextMuted")
            table.insert(rows, empty)
        end

        countBadge.Text = tostring(activeCount)
    end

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

    win:OnActiveModulesChanged(function()
        if root and root.Parent then
            Rebuild()
        end
    end)

    Track(lib._ScreenGui.Destroying:Connect(function()
        self:Destroy()
    end))

    Rebuild()
    return self
end

return KeybindList
