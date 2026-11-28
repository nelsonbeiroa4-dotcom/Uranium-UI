--[[
    Uranium ThemeManager
    Obsidian-style live Theme Manager with Built-in Presets & Custom Theme Files
]]

local HttpService = game:GetService("HttpService")

local ThemeManager = {
    Folder = "Uranium",
    Library = nil,
    BuiltInThemes = {
        ["Uranium"] = {
            Accent        = "#A3E635",
            WindowBg      = "#0D0F0D",
            SidebarBg     = "#161816",
            CardBg        = "#161816",
            ElementBg     = "#1D201D",
            CardStroke    = "#252925",
            TextPrimary   = "#F4F7F4",
        },
        ["Obsidian"] = {
            Accent        = "#7C5CFF",
            WindowBg      = "#0C0C10",
            SidebarBg     = "#14141B",
            CardBg        = "#14141B",
            ElementBg     = "#1C1C26",
            CardStroke    = "#262634",
            TextPrimary   = "#F3F3F9",
        },
        ["Crimson"] = {
            Accent        = "#F43F5E",
            WindowBg      = "#0F0C0D",
            SidebarBg     = "#181315",
            CardBg        = "#181315",
            ElementBg     = "#221A1D",
            CardStroke    = "#312428",
            TextPrimary   = "#FAF4F5",
        },
        ["Cyber Cyan"] = {
            Accent        = "#22D3EE",
            WindowBg      = "#0A0F12",
            SidebarBg     = "#11191E",
            CardBg        = "#11191E",
            ElementBg     = "#18242B",
            CardStroke    = "#22333D",
            TextPrimary   = "#F0FAFC",
        },
        ["Amber Gold"] = {
            Accent        = "#F59E0B",
            WindowBg      = "#0F0E0B",
            SidebarBg     = "#181612",
            CardBg        = "#181612",
            ElementBg     = "#221F18",
            CardStroke    = "#322D22",
            TextPrimary   = "#FAF8F2",
        },
        ["Emerald"] = {
            Accent        = "#10B981",
            WindowBg      = "#0B0F0E",
            SidebarBg     = "#121A17",
            CardBg        = "#121A17",
            ElementBg     = "#192420",
            CardStroke    = "#24352E",
            TextPrimary   = "#F2FAF7",
        },
        ["Rose"] = {
            Accent        = "#EC4899",
            WindowBg      = "#100C10",
            SidebarBg     = "#1A141A",
            CardBg        = "#1A141A",
            ElementBg     = "#241C24",
            CardStroke    = "#342734",
            TextPrimary   = "#FAF4FA",
        },
        ["Monochrome"] = {
            Accent        = "#E5E7EB",
            WindowBg      = "#0B0B0B",
            SidebarBg     = "#141414",
            CardBg        = "#141414",
            ElementBg     = "#1E1E1E",
            CardStroke    = "#2B2B2B",
            TextPrimary   = "#FAFAFA",
        },
    },
    ThemeFields = {
        { Key = "Accent",      Flag = "Theme_Accent",      Title = "Accent Color" },
        { Key = "WindowBg",    Flag = "Theme_WindowBg",    Title = "Background Color" },
        { Key = "SidebarBg",   Flag = "Theme_SidebarBg",   Title = "Sidebar Color" },
        { Key = "CardBg",      Flag = "Theme_CardBg",      Title = "Card Color" },
        { Key = "ElementBg",   Flag = "Theme_ElementBg",   Title = "Element Color" },
        { Key = "CardStroke",  Flag = "Theme_CardStroke",  Title = "Outline Color" },
        { Key = "TextPrimary", Flag = "Theme_TextPrimary", Title = "Font Color" },
    },
}

local function HasFS()
    return isfolder and makefolder and isfile and writefile and readfile and listfiles and delfile
end

local function HexToColor3(hex)
    hex = tostring(hex or ""):gsub("#", "")
    if #hex == 6 then
        local r = tonumber(hex:sub(1, 2), 16)
        local g = tonumber(hex:sub(3, 4), 16)
        local b = tonumber(hex:sub(5, 6), 16)
        if r and g and b then
            return Color3.fromRGB(r, g, b)
        end
    end
    return nil
end

local function Color3ToHex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

function ThemeManager:SetLibrary(lib)
    self.Library = lib
end

function ThemeManager:SetFolder(folder)
    self.Folder = tostring(folder or "Uranium")
    self:BuildFolderTree()
end

function ThemeManager:BuildFolderTree()
    if not HasFS() then return end
    local sub = (self == ThemeManager) and "/themes" or "/settings"
    local paths = { self.Folder, self.Folder .. sub }
    for _, p in ipairs(paths) do
        local parts = string.split(p, "/")
        local cur = ""
        for _, part in ipairs(parts) do
            cur = (cur == "") and part or (cur .. "/" .. part)
            local ok, exists = pcall(isfolder, cur)
            if not ok or not exists then
                pcall(makefolder, cur)
            end
        end
    end
end

function ThemeManager:GetCustomThemes()
    local list = {}
    if not HasFS() then return list end
    self:BuildFolderTree()
    local ok, files = pcall(listfiles, self.Folder .. "/themes")
    if ok and type(files) == "table" then
        for _, file in ipairs(files) do
            local normalized = tostring(file):gsub("\\", "/")
            local name = normalized:match("([^/]+)%.json$")
            if name then
                table.insert(list, name)
            end
        end
    end
    table.sort(list)
    return list
end

function ThemeManager:GetAllThemeNames()
    local names = {}
    for k in pairs(self.BuiltInThemes) do
        table.insert(names, k)
    end
    table.sort(names, function(a, b)
        if a == "Uranium" then return true end
        if b == "Uranium" then return false end
        return a < b
    end)
    for _, custom in ipairs(self:GetCustomThemes()) do
        if not self.BuiltInThemes[custom] then
            table.insert(names, custom)
        end
    end
    return names
end

function ThemeManager:ApplyTheme(name)
    if not self.Library then return false end

    local data = self.BuiltInThemes[name]
    if not data and HasFS() then
        local filePath = self.Folder .. "/themes/" .. tostring(name) .. ".json"
        if isfile(filePath) then
            local ok, decoded = pcall(function()
                return HttpService:JSONDecode(readfile(filePath))
            end)
            if ok and type(decoded) == "table" then
                data = decoded
            end
        end
    end

    if not data then return false end

    local colorMap = {}
    for _, field in ipairs(self.ThemeFields) do
        local hex = data[field.Key]
        local col = hex and HexToColor3(hex)
        if col then
            colorMap[field.Key] = col
            local flagObj = self.Library.Flags[field.Flag]
            if flagObj and flagObj.SetValue then
                flagObj:SetValue(col, true)
            end
        end
    end

    self.Library:ApplyTheme(colorMap)
    return true
end

function ThemeManager:SaveCustomTheme(name)
    if not self.Library then return false, "Library not set" end
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "Theme name cannot be empty" end
    if not HasFS() then return false, "Executor filesystem unavailable" end

    self:BuildFolderTree()
    local payload = {}
    for _, field in ipairs(self.ThemeFields) do
        local col = self.Library.Theme[field.Key]
        if typeof(col) == "Color3" then
            payload[field.Key] = Color3ToHex(col)
        end
    end

    local ok, err = pcall(function()
        writefile(self.Folder .. "/themes/" .. name .. ".json", HttpService:JSONEncode(payload))
    end)
    return ok, err
end

function ThemeManager:DeleteCustomTheme(name)
    if not HasFS() then return false, "Executor filesystem unavailable" end
    if self.BuiltInThemes[name] then return false, "Cannot delete a built-in theme" end
    local path = self.Folder .. "/themes/" .. tostring(name) .. ".json"
    if isfile(path) then
        pcall(delfile, path)
        return true
    end
    return false, "Theme file not found"
end

function ThemeManager:SaveDefault(name)
    if not HasFS() then return false end
    self:BuildFolderTree()
    pcall(writefile, self.Folder .. "/themes/default.txt", tostring(name))
    return true
end

function ThemeManager:LoadDefault()
    if not HasFS() then return end
    local path = self.Folder .. "/themes/default.txt"
    if isfile(path) then
        local ok, name = pcall(readfile, path)
        if ok and name and name ~= "" then
            name = name:gsub("^%s+", ""):gsub("%s+$", "")
            self:ApplyTheme(name)
            if self.Library and self.Library.Flags["Theme_List"] then
                self.Library.Flags["Theme_List"]:SetValue(name, true)
            end
        end
    end
end

function ThemeManager:ApplyToSection(section)
    assert(self.Library, "ThemeManager:SetLibrary(Uranium) must be called first.")

    local themeDropdown = section:AddDropdown({
        Title = "Theme Preset",
        Values = self:GetAllThemeNames(),
        Default = "Uranium",
        Flag = "Theme_List",
        Callback = function(selected)
            self:ApplyTheme(selected)
        end,
    })

    for _, field in ipairs(self.ThemeFields) do
        section:AddColorPicker({
            Title = field.Title,
            Default = self.Library.Theme[field.Key],
            Flag = field.Flag,
            Callback = function(col)
                self.Library:ApplyTheme({ [field.Key] = col })
            end,
        })
    end

    section:AddDivider()

    local customNameInput = section:AddInput({
        Title = "Custom Theme",
        Placeholder = "MyTheme",
        Flag = "Theme_CustomName",
    })

    section:AddButton({
        Title = "Save Custom Theme",
        Icon = "save",
        Style = "Primary",
        Callback = function()
            local name = customNameInput:GetValue()
            local ok, err = self:SaveCustomTheme(name)
            if ok then
                themeDropdown:SetValues(self:GetAllThemeNames())
                themeDropdown:SetValue(name, true)
                self.Library:Notify({ Title = "Theme Saved", Content = "Saved theme '" .. name .. "'.", Type = "Success", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Save Failed", Content = tostring(err), Type = "Error", Duration = 3 })
            end
        end,
    })

    section:AddButton({
        Title = "Set Selected as Default",
        Icon = "check-circle",
        Style = "Secondary",
        Callback = function()
            local chosen = themeDropdown:GetValue()
            if chosen and self:SaveDefault(chosen) then
                self.Library:Notify({ Title = "Default Theme", Content = "'" .. tostring(chosen) .. "' will load automatically.", Type = "Success", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Unavailable", Content = "Filesystem not supported.", Type = "Warning", Duration = 2.5 })
            end
        end,
    })

    section:AddButton({
        Title = "Delete Custom Theme",
        Icon = "trash-2",
        Style = "Danger",
        Callback = function()
            local chosen = themeDropdown:GetValue()
            local ok, err = self:DeleteCustomTheme(chosen)
            if ok then
                themeDropdown:SetValues(self:GetAllThemeNames())
                themeDropdown:SetValue("Uranium")
                self.Library:Notify({ Title = "Theme Deleted", Content = "Deleted '" .. tostring(chosen) .. "'.", Type = "Info", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Delete Failed", Content = tostring(err), Type = "Warning", Duration = 2.5 })
            end
        end,
    })

    self:LoadDefault()
end

function ThemeManager:ApplyToTab(tab)
    local sec = tab:AddSection({
        Title = "Themes",
        Subtitle = "Live color presets & custom themes",
        Icon = "palette",
        Side = "Left",
    })
    self:ApplyToSection(sec)
    return sec
end

return ThemeManager
