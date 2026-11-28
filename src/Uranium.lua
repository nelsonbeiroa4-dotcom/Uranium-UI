-- Uranium UI | Premium Roblox interface library
-- Version 0.1.0
-- Lucide names are accepted by the API. Map them to Roblox image assets with options.Icons,
-- because Roblox ImageLabels cannot render raw SVG files.

local Uranium = { Version = "0.1.0" }
Uranium.__index = Uranium

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Player = Players.LocalPlayer

local DefaultTheme = {
    Background = Color3.fromRGB(13, 14, 14),
    Sidebar = Color3.fromRGB(23, 24, 24),
    Surface = Color3.fromRGB(27, 28, 28),
    Raised = Color3.fromRGB(34, 36, 35),
    Hover = Color3.fromRGB(43, 45, 43),
    Border = Color3.fromRGB(49, 51, 49),
    Text = Color3.fromRGB(246, 247, 243),
    Muted = Color3.fromRGB(151, 155, 148),
    Subtle = Color3.fromRGB(105, 110, 103),
    Accent = Color3.fromRGB(177, 255, 67),
}

local function new(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function round(obj, px)
    new("UICorner", { CornerRadius = UDim.new(0, px or 9) }, obj)
end
local function outline(obj, color, transparency)
    new("UIStroke", { Color = color, Transparency = transparency or 0, Thickness = 1 }, obj)
end
local function inset(obj, l, r, t, b)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or 0),
        PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or 0),
    }, obj)
end
local function label(parent, value, size, color, font)
    return new("TextLabel", {
        BackgroundTransparency = 1, Text = tostring(value or ""), TextSize = size or 12,
        TextColor3 = color, Font = font or Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Size = UDim2.new(1, 0, 0, 19),
    }, parent)
end
local function animate(obj, props, duration)
    TweenService:Create(obj, TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props):Play()
end
local function hover(button, base, over)
    button.MouseEnter:Connect(function() animate(button, { BackgroundColor3 = over }) end)
    button.MouseLeave:Connect(function() animate(button, { BackgroundColor3 = base }) end)
end
local function parentGui()
    if typeof(gethui) == "function" then
        local ok, gui = pcall(gethui)
        if ok and gui then return gui end
    end
    local ok, core = pcall(function() return game:GetService("CoreGui") end)
    if ok and core then return core end
    return Player:WaitForChild("PlayerGui")
end
-- Built-in Lucide Roblox asset catalog. Names use Lucide's kebab-case identifiers.
-- IDs are Roblox image assets, so they render directly in executor-created ImageLabels.
local Lucide = {
    ["activity"]="10709752035", ["chart-line"]="10723426393",
    ["chart-no-axes-combined"]="10723426393", ["layout-dashboard"]="10723424646",
    ["home"]="10723407389", ["house"]="10723407389",
    ["file-text"]="10723433811", ["files"]="10723433811",
    ["lightbulb"]="10723425852", ["settings"]="10734950309",
    ["settings-2"]="10734950020", ["sliders-horizontal"]="10734963191",
    ["plug"]="10734930886", ["circle-help"]="10723425685",
    ["user"]="10747373176", ["user-round"]="10747373176",
    ["users"]="10747373426", ["terminal"]="10734982144",
    ["shield"]="10734951847", ["pie-chart"]="10734921727", ["chart-pie"]="10734921727",
    ["package"]="10734909540", ["search"]="10734943674", ["zap"]="107233? ",
    ["refresh-cw"]="10734933222", ["calendar"]="107097? ",
    ["x"]="10747384394",
    ["trending-up"]="10747363465", ["wallet"]="10747376205",
    ["chart-pie"]="10734921727", ["user-check"]="10747371901",
}
local function icon(parent, name, icons, color, size)
    local asset = icons and icons[name]
    if not asset then
        local id = Lucide[name]
        if id and not string.find(id, "%?") then asset = "rbxassetid://" .. id end
    elseif type(asset) == "number" then
        asset = "rbxassetid://" .. tostring(asset)
    end
    if asset then
        return new("ImageLabel", { BackgroundTransparency = 1, Image = asset, ImageColor3 = color,
            Size = UDim2.fromOffset(size or 16, size or 16), ScaleType = Enum.ScaleType.Fit }, parent)
    end
    local fallback = label(parent, "◇", 15, color, Enum.Font.GothamMedium)
    fallback.TextXAlignment = Enum.TextXAlignment.Center
    fallback.Size = UDim2.fromOffset(size or 16, size or 16)
    return fallback
end

function Uranium:CreateWindow(options)
    options = options or {}
    local window = setmetatable({}, Uranium)
    window.Options = options
    window.Theme = table.clone(DefaultTheme)
    for k, v in pairs(options.Theme or {}) do if window.Theme[k] ~= nil then window.Theme[k] = v end end
    if options.Accent then window.Theme.Accent = options.Accent end
    window.Icons = options.Icons or {}
    window.Tabs, window.ActiveTab = {}, nil
    local T = window.Theme

    local gui = new("ScreenGui", { Name = "Uranium_" .. HttpService:GenerateGUID(false),
        ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, parentGui())
    window.Gui = gui
    local root = new("Frame", { Name = "Window", AnchorPoint = Vector2.new(.5, .5),
        Position = UDim2.fromScale(.5, .5), Size = options.Size or UDim2.fromOffset(940, 590),
        BackgroundColor3 = T.Background, BorderSizePixel = 0, ClipsDescendants = true }, gui)
    round(root, 16); outline(root, T.Border, .15); window.Root = root

    -- Fixed navigation rail: intentionally no customization API.
    local sidebar = new("Frame", { Name = "Sidebar", Size = UDim2.new(0, 202, 1, 0),
        BackgroundColor3 = T.Sidebar, BorderSizePixel = 0 }, root)
    window.Sidebar = sidebar
    local brand = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(17, 17),
        Size = UDim2.new(1, -34, 0, 38) }, sidebar)
    local mark = new("Frame", { BackgroundColor3 = T.Accent, Size = UDim2.fromOffset(27, 27),
        Position = UDim2.fromOffset(0, 4), BorderSizePixel = 0 }, brand)
    round(mark, 9)
    label(brand, options.Brand or "Uranium", 15, T.Text, Enum.Font.GothamBold).Position = UDim2.fromOffset(37, 0)
    local sub = label(brand, options.BrandSubtitle or "SCRIPT INTERFACE", 8, T.Subtle, Enum.Font.GothamMedium)
    sub.Position = UDim2.fromOffset(37, 19)
    local navCaption = label(sidebar, options.NavigationTitle or "WORKSPACE", 9, T.Subtle, Enum.Font.GothamBold)
    navCaption.Position = UDim2.fromOffset(19, 76)
    navCaption.Size = UDim2.new(1, -38, 0, 16)
    local nav = new("ScrollingFrame", { Name = "Navigation", BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(10, 98), Size = UDim2.new(1, -20, 1, -165),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 2, ScrollBarImageColor3 = T.Border }, sidebar)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, nav)
    local footer = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 14, 1, -56),
        Size = UDim2.new(1, -28, 0, 42) }, sidebar)
    new("Frame", { BackgroundColor3 = T.Border, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) }, footer)
    local footTitle = label(footer, options.FooterTitle or (Player and Player.DisplayName) or "User", 11, T.Text, Enum.Font.GothamMedium)
    footTitle.Position = UDim2.fromOffset(0, 8)
    local footSub = label(footer, options.FooterSubtitle or "Ready to execute", 9, T.Subtle)
    footSub.Position = UDim2.fromOffset(0, 23)

    local content = new("Frame", { Name = "Content", BackgroundTransparency = 1,
        Position = UDim2.fromOffset(202, 0), Size = UDim2.new(1, -202, 1, 0) }, root)
    window.Content = content
    local top = new("Frame", { Name = "Topbar", BackgroundTransparency = 1,
        Position = UDim2.fromOffset(26, 15), Size = UDim2.new(1, -52, 0, 43) }, content)
    local pageTitle = label(top, options.Title or "Dashboard", 21, T.Text, Enum.Font.GothamBold)
    pageTitle.Size = UDim2.new(.42, 0, 1, 0); window.PageTitle = pageTitle
    local search = new("TextBox", { Name = "Search", PlaceholderText = "Search anything",
        PlaceholderColor3 = T.Subtle, Text = "", TextColor3 = T.Text, TextSize = 11,
        Font = Enum.Font.Gotham, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundColor3 = T.Surface, BorderSizePixel = 0, Position = UDim2.new(1, -246, 0, 2),
        Size = UDim2.fromOffset(204, 36) }, top)
    round(search, 18); outline(search, T.Border, .45); inset(search, 34, 8, 0, 0)
    local searchIcon = icon(top, "search", window.Icons, T.Subtle, 15)
    searchIcon.Position = UDim2.new(1, -232, 0, 12)
    window.Search = search
    local close = new("TextButton", { Text = "", TextSize = 18, Font = Enum.Font.Gotham,
        TextColor3 = T.Muted, BackgroundColor3 = T.Surface, BorderSizePixel = 0,
        Position = UDim2.new(1, -36, 0, 2), Size = UDim2.fromOffset(36, 36), AutoButtonColor = false }, top)
    round(close, 18); hover(close, T.Surface, T.Hover)
    local closeIcon = icon(close, "x", window.Icons, T.Muted, 14)
    closeIcon.AnchorPoint = Vector2.new(.5, .5); closeIcon.Position = UDim2.fromScale(.5, .5)
    close.MouseButton1Click:Connect(function() gui:Destroy() end)
    local pages = new("Frame", { Name = "Pages", BackgroundTransparency = 1,
        Position = UDim2.fromOffset(26, 72), Size = UDim2.new(1, -52, 1, -94) }, content)
    window.Pages, window._Nav = pages, nav
    search:GetPropertyChangedSignal("Text"):Connect(function()
        window.SearchQuery = string.lower(search.Text)
        window:_ApplySearch()
    end)

    -- Drag only from the small brand handle. Navigation and top actions stay fixed.
    local dragging, dragInput, dragStart, startPos
    brand.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, input.Position, root.Position
            input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    return window
end

function Uranium:_ApplySearch()
    local query = self.SearchQuery or ""
    for _, tab in ipairs(self.Tabs) do
        for _, item in ipairs(tab.Items) do
            item.Container.Visible = query == "" or string.find(string.lower(item.SearchText), query, 1, true) ~= nil
        end
    end
end

function Uranium:CreateTab(options)
    options = options or {}
    local tab = { Name = options.Name or ("Tab " .. (#self.Tabs + 1)),
        IconName = options.Icon or "circle", Items = {}, Window = self }
    local T = self.Theme
    local button = new("TextButton", { Text = "", BackgroundColor3 = T.Sidebar,
        BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 36), AutoButtonColor = false }, self._Nav)
    round(button, 9)
    local img = icon(button, tab.IconName, self.Icons, T.Muted, 16)
    img.Position = UDim2.fromOffset(11, 10)
    local name = label(button, tab.Name, 11, T.Muted, Enum.Font.GothamMedium)
    name.Position = UDim2.fromOffset(38, 0); name.Size = UDim2.new(1, -44, 1, 0)
    local page = new("ScrollingFrame", { Name = "Page_" .. tab.Name, BackgroundTransparency = 1,
        BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
        ScrollBarImageColor3 = T.Border, Visible = false }, self.Pages)
    new("UIListLayout", { Padding = UDim.new(0, 13), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    inset(page, 0, 5, 0, 12)
    tab.Button, tab.Label, tab.IconObject, tab.Page = button, name, img, page
    table.insert(self.Tabs, tab)
    button.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    -- Keep the selected white pill selected after the pointer leaves it.
    button.MouseEnter:Connect(function()
        if self.ActiveTab ~= tab then animate(button, { BackgroundColor3 = T.Hover }) end
    end)
    button.MouseLeave:Connect(function()
        if self.ActiveTab ~= tab then animate(button, { BackgroundColor3 = T.Sidebar }) end
    end)
    if #self.Tabs == 1 or options.Selected then self:SelectTab(tab) end
    return setmetatable(tab, { __index = Uranium.Tab })
end

function Uranium:SelectTab(tab)
    if type(tab) == "string" then
        for _, candidate in ipairs(self.Tabs) do if candidate.Name == tab then tab = candidate break end end
    end
    if not tab then return end
    self.ActiveTab = tab; self.PageTitle.Text = tab.Name
    for _, item in ipairs(self.Tabs) do
        local active = item == tab
        item.Page.Visible = active
        item.Button.BackgroundColor3 = active and self.Theme.Text or self.Theme.Sidebar
        item.Label.TextColor3 = active and self.Theme.Background or self.Theme.Text
        if item.IconObject:IsA("ImageLabel") then
            item.IconObject.ImageColor3 = active and self.Theme.Background or self.Theme.Muted
        else
            item.IconObject.TextColor3 = active and self.Theme.Background or self.Theme.Muted
        end
    end
end

Uranium.Grid = {}
function Uranium.Tab:CreateGrid(options)
    options = options or {}
    local columns = math.max(1, options.Columns or 3)
    local gap = options.Gap or 12
    local cellHeight = options.CellHeight or 132
    local holder = new("Frame", { Name = "DashboardGrid", BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0) }, self.Page)
    local layout = new("UIGridLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        CellPadding = UDim2.fromOffset(gap, gap),
        CellSize = UDim2.new(1 / columns, -gap * (columns - 1) / columns, 0, cellHeight),
    }, holder)
    local function resize()
        holder.Size = UDim2.new(1, 0, 0, layout.AbsoluteContentSize.Y)
    end
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)
    task.defer(resize)
    return setmetatable({ Tab = self, Holder = holder, Columns = columns, CellHeight = cellHeight }, { __index = Uranium.Grid })
end

local function cardBase(parent, theme, title, iconName)
    local card = new("Frame", { BackgroundColor3 = theme.Surface, BorderSizePixel = 0,
        ClipsDescendants = true }, parent)
    round(card, 13); outline(card, theme.Border, .48)
    if iconName then
        local iconBack = new("Frame", { BackgroundColor3 = theme.Raised, Position = UDim2.fromOffset(13, 13),
            Size = UDim2.fromOffset(30, 30), BorderSizePixel = 0 }, card)
        round(iconBack, 9)
        local img = icon(iconBack, iconName, nil, theme.Text, 16)
        img.AnchorPoint = Vector2.new(.5, .5); img.Position = UDim2.fromScale(.5, .5)
    end
    if title then
        local heading = label(card, title, 11, theme.Muted, Enum.Font.GothamMedium)
        heading.Position = UDim2.fromOffset(14, 53)
        heading.Size = UDim2.new(1, -28, 0, 18)
    end
    return card
end

function Uranium.Grid:CreateMetricCard(options)
    options = options or {}
    local T = self.Tab.Window.Theme
    local card = cardBase(self.Holder, T, options.Title or "Metric", options.Icon)
    local value = label(card, options.Value or "0", options.ValueSize or 25, T.Text, Enum.Font.GothamBold)
    value.Position = UDim2.fromOffset(14, 76)
    value.Size = UDim2.new(1, -28, 0, 31)
    local trendText = options.Trend or ""
    if trendText ~= "" then
        local trend = label(card, trendText, 10, options.TrendColor or T.Accent, Enum.Font.GothamSemibold)
        trend.Position = UDim2.fromOffset(14, 108)
        trend.Size = UDim2.new(1, -28, 0, 16)
    end
    if options.Description then
        local desc = label(card, options.Description, 9, T.Subtle)
        desc.Position = UDim2.new(0, 14, 1, -22)
        desc.Size = UDim2.new(1, -28, 0, 14)
    end
    return { Frame = card, Value = value }
end

function Uranium.Grid:CreateCard(options)
    options = options or {}
    local T = self.Tab.Window.Theme
    local card = cardBase(self.Holder, T, options.Title or "Panel", options.Icon)
    if options.Value then
        local value = label(card, options.Value, 22, T.Text, Enum.Font.GothamBold)
        value.Position = UDim2.fromOffset(14, 78)
        value.Size = UDim2.new(1, -28, 0, 30)
    end
    if options.Description then
        local desc = label(card, options.Description, 10, T.Muted)
        desc.Position = UDim2.fromOffset(14, options.Value and 112 or 82)
        desc.Size = UDim2.new(1, -28, 0, 36)
        desc.TextWrapped = true
        desc.TextYAlignment = Enum.TextYAlignment.Top
    end
    if options.Build then task.spawn(options.Build, card, T) end
    return card
end

Uranium.Tab = {}
function Uranium.Tab:CreateSection(title)
    local T = self.Window.Theme
    local card = new("Frame", { Name = "Section_" .. (title or "Section"),
        BackgroundColor3 = T.Surface, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y }, self.Page)
    round(card, 13); outline(card, T.Border, .5); inset(card, 15, 15, 13, 14)
    new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, card)
    local heading = label(card, title or "Section", 13, T.Text, Enum.Font.GothamBold)
    heading.Size = UDim2.new(1, 0, 0, 20)
    return setmetatable({ Tab = self, Container = card }, { __index = Uranium.Section })
end

Uranium.Section = {}
local function register(section, name, container)
    table.insert(section.Tab.Items, { SearchText = string.lower(name or ""), Container = container })
end
function Uranium.Section:CreateLabel(options)
    options = type(options) == "table" and options or { Text = tostring(options) }
    local obj = label(self.Container, options.Text or options.Name, options.TextSize or 11,
        self.Tab.Window.Theme.Muted)
    obj.Size = UDim2.new(1, 0, 0, 20); register(self, options.Name or options.Text or "Label", obj)
    return obj
end
function Uranium.Section:CreateParagraph(options)
    options = options or {}
    local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y }, self.Container)
    local title = label(holder, options.Title or "Information", 12, self.Tab.Window.Theme.Text, Enum.Font.GothamSemibold)
    title.Size = UDim2.new(1, 0, 0, 18)
    local body = label(holder, options.Content or "", 11, self.Tab.Window.Theme.Muted)
    body.Position = UDim2.fromOffset(0, 21); body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y; body.TextWrapped = true
    register(self, options.Title or "Paragraph", holder); return holder
end
function Uranium.Section:CreateButton(options)
    options = options or {}; local T = self.Tab.Window.Theme
    local b = new("TextButton", { Text = "", BackgroundColor3 = T.Raised, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 39), AutoButtonColor = false }, self.Container)
    round(b, 9); outline(b, T.Border, .55)
    local title = label(b, options.Name or "Button", 11, T.Text, Enum.Font.GothamMedium)
    title.Position = UDim2.fromOffset(12, 0); title.Size = UDim2.new(1, -44, 1, 0)
    local arrow = label(b, "→", 16, T.Muted); arrow.Position = UDim2.new(1, -31, 0, 0)
    arrow.Size = UDim2.fromOffset(20, 39); arrow.TextXAlignment = Enum.TextXAlignment.Center
    hover(b, T.Raised, T.Hover)
    b.MouseButton1Click:Connect(function() if options.Callback then task.spawn(options.Callback) end end)
    register(self, options.Name or "Button", b); return b
end
function Uranium.Section:CreateToggle(options)
    options = options or {}; local T = self.Tab.Window.Theme; local state = options.Default == true
    local row = new("TextButton", { Text = "", BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 34), AutoButtonColor = false }, self.Container)
    local title = label(row, options.Name or "Toggle", 11, T.Text, Enum.Font.GothamMedium)
    title.Size = UDim2.new(1, -60, 1, 0)
    local track = new("Frame", { BackgroundColor3 = state and T.Accent or T.Border,
        Position = UDim2.new(1, -43, .5, -10), Size = UDim2.fromOffset(40, 20), BorderSizePixel = 0 }, row)
    round(track, 12)
    local knob = new("Frame", { BackgroundColor3 = state and T.Background or T.Text,
        Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2),
        Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0 }, track); round(knob, 9)
    local function set(value, silent)
        state = value == true
        animate(track, { BackgroundColor3 = state and T.Accent or T.Border })
        animate(knob, { Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2),
            BackgroundColor3 = state and T.Background or T.Text })
        if not silent and options.Callback then options.Callback(state) end
    end
    row.MouseButton1Click:Connect(function() set(not state) end)
    register(self, options.Name or "Toggle", row)
    return { Set = set, Get = function() return state end }
end
function Uranium.Section:CreateSlider(options)
    options = options or {}; local T = self.Tab.Window.Theme
    local min, max = options.Min or 0, options.Max or 100
    local value = math.clamp(options.Default or min, min, max)
    local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 53) }, self.Container)
    local title = label(holder, options.Name or "Slider", 11, T.Text, Enum.Font.GothamMedium)
    title.Size = UDim2.new(.75, 0, 0, 18)
    local val = label(holder, value, 10, T.Muted); val.TextXAlignment = Enum.TextXAlignment.Right
    val.Position = UDim2.new(.75, 0, 0, 0); val.Size = UDim2.new(.25, 0, 0, 18)
    local bar = new("Frame", { BackgroundColor3 = T.Border, Position = UDim2.fromOffset(0, 31),
        Size = UDim2.new(1, 0, 0, 5), BorderSizePixel = 0 }, holder); round(bar, 5)
    local fill = new("Frame", { BackgroundColor3 = T.Accent, Size = UDim2.new((value-min)/math.max(max-min,1), 0, 1, 0), BorderSizePixel = 0 }, bar); round(fill, 5)
    local knob = new("Frame", { BackgroundColor3 = T.Text, AnchorPoint = Vector2.new(.5,.5),
        Position = UDim2.new((value-min)/math.max(max-min,1),0,.5,0), Size = UDim2.fromOffset(13,13), BorderSizePixel = 0 }, bar); round(knob, 8)
    local function set(v, silent)
        value = math.clamp(v, min, max); local ratio = (value-min)/math.max(max-min,1)
        fill.Size = UDim2.new(ratio,0,1,0); knob.Position = UDim2.new(ratio,0,.5,0); val.Text = tostring(value)
        if not silent and options.Callback then options.Callback(value) end
    end
    local dragging = false
    local function update(input)
        local ratio = math.clamp((input.Position.X-bar.AbsolutePosition.X)/bar.AbsoluteSize.X,0,1)
        local step = options.Step or 1; set(math.floor((min+(max-min)*ratio)/step+.5)*step)
    end
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging=true; update(input) end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then update(input) end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging=false end
    end)
    register(self, options.Name or "Slider", holder); return { Set=set, Get=function() return value end }
end
function Uranium.Section:CreateInput(options)
    options = options or {}; local T = self.Tab.Window.Theme
    local holder = new("Frame", { BackgroundTransparency=1, Size=UDim2.new(1,0,0,57) }, self.Container)
    local title = label(holder, options.Name or "Input", 11, T.Text, Enum.Font.GothamMedium)
    title.Size = UDim2.new(1,0,0,17)
    local box = new("TextBox", { BackgroundColor3=T.Raised, BorderSizePixel=0, Position=UDim2.fromOffset(0,23),
        Size=UDim2.new(1,0,0,32), Text=options.Default or "", PlaceholderText=options.Placeholder or "Enter a value...",
        PlaceholderColor3=T.Subtle, TextColor3=T.Text, TextSize=11, Font=Enum.Font.Gotham,
        ClearTextOnFocus=false, TextXAlignment=Enum.TextXAlignment.Left }, holder)
    round(box,8); outline(box,T.Border,.55); inset(box,10,10,0,0)
    box.FocusLost:Connect(function(enter) if options.Callback then options.Callback(box.Text,enter) end end)
    register(self, options.Name or "Input", holder); return box
end
function Uranium.Section:CreateDivider()
    return new("Frame", { BackgroundColor3=self.Tab.Window.Theme.Border, BorderSizePixel=0,
        Size=UDim2.new(1,0,0,1) }, self.Container)
end
function Uranium:Destroy()
    if self.Gui then self.Gui:Destroy() end
end

return Uranium
