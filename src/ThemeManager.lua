--[[
    Uranium UI - Advanced ThemeManager v2.5
    Live theme editor, built-in presets, JSON persistence & clipboard share
]]

local HttpService = game:GetService("HttpService")

local ThemeManager = {
    Library = nil,
    Folder = "Uranium",
    CurrentPreset = "Uranium Lime",
    _Pickers = {},
    _UpdatingPickers = false,
    _AdvancedControls = {},
    _UpdatingAdvanced = false,
}

ThemeManager.ThemeFields = {
    { Key = "Accent",        Title = "Accent Color" },
    { Key = "WindowBg",      Title = "Window Background" },
    { Key = "SidebarBg",     Title = "Sidebar Background" },
    { Key = "CardBg",        Title = "Card Background" },
    { Key = "ElementBg",     Title = "Element Background" },
    { Key = "CardStroke",    Title = "Border / Stroke" },
    { Key = "TextPrimary",   Title = "Primary Text" },
    { Key = "TextSecondary", Title = "Secondary Text" },
}

ThemeManager.Presets = {
    ["Uranium Lime"] = {
        WindowBg      = "#0D0F0D",
        SidebarBg     = "#161816",
        CardBg        = "#161816",
        ElementBg     = "#1D201D",
        CardStroke    = "#252925",
        ActiveTabBg   = "#F6F8F6",
        ActiveTabText = "#0F110F",
        TextPrimary   = "#F4F7F4",
        TextSecondary = "#B0B6B0",
        TextMuted     = "#848A84",
        Accent        = "#A3E635",
    },
    ["Obsidian Violet"] = {
        WindowBg      = "#0C0B10",
        SidebarBg     = "#14121B",
        CardBg        = "#14121B",
        ElementBg     = "#1C1926",
        CardStroke    = "#2B263B",
        ActiveTabBg   = "#F3F1FA",
        ActiveTabText = "#100E16",
        TextPrimary   = "#F4F2FA",
        TextSecondary = "#B2ACC4",
        TextMuted     = "#7D7691",
        Accent        = "#A78BFA",
    },
    ["Cyber Cyan"] = {
        WindowBg      = "#090E12",
        SidebarBg     = "#10171E",
        CardBg        = "#10171E",
        ElementBg     = "#17212B",
        CardStroke    = "#223240",
        ActiveTabBg   = "#EFF8FF",
        ActiveTabText = "#0A1118",
        TextPrimary   = "#F0F8FF",
        TextSecondary = "#9EB7CC",
        TextMuted     = "#688299",
        Accent        = "#22D3EE",
    },
    ["Crimson Core"] = {
        WindowBg      = "#100B0C",
        SidebarBg     = "#191113",
        CardBg        = "#191113",
        ElementBg     = "#24171A",
        CardStroke    = "#362226",
        ActiveTabBg   = "#FDF2F2",
        ActiveTabText = "#140B0C",
        TextPrimary   = "#FAF2F2",
        TextSecondary = "#C4A7AB",
        TextMuted     = "#8A6D72",
        Accent        = "#FB7185",
    },
    ["Amber Gold"] = {
        WindowBg      = "#0F0D0A",
        SidebarBg     = "#181510",
        CardBg        = "#181510",
        ElementBg     = "#221E16",
        CardStroke    = "#332C20",
        ActiveTabBg   = "#FEFCE8",
        ActiveTabText = "#14110B",
        TextPrimary   = "#FAF7F0",
        TextSecondary = "#C2B9A5",
        TextMuted     = "#877E6B",
        Accent        = "#FBBF24",
    },
    ["Monochrome"] = {
        WindowBg      = "#0A0A0A",
        SidebarBg     = "#141414",
        CardBg        = "#141414",
        ElementBg     = "#1E1E1E",
        CardStroke    = "#2E2E2E",
        ActiveTabBg   = "#FFFFFF",
        ActiveTabText = "#0A0A0A",
        TextPrimary   = "#F5F5F5",
        TextSecondary = "#B5B5B5",
        TextMuted     = "#7A7A7A",
        Accent        = "#E5E5E5",
    },
}

-- ============================================================================
-- HELPERS (Color & Safe Filesystem)
-- ============================================================================
local function ColorToHex(c)
    return string.format(
        "#%02X%02X%02X",
        math.floor(c.R * 255 + 0.5),
        math.floor(c.G * 255 + 0.5),
        math.floor(c.B * 255 + 0.5)
    )
end

local function HexToColor(hex)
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

local function HasFS()
    return type(makefolder) == "function"
        and type(isfolder) == "function"
        and type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
        and type(listfiles) == "function"
end

local function NormalizePath(p)
    return (tostring(p or ""):gsub("\\", "/"))
end

function ThemeManager:_EnsureFolders()
    if not HasFS() then return false end
    local parts = string.split(NormalizePath(self.Folder) .. "/themes", "/")
    local acc = ""
    for _, part in ipairs(parts) do
        if part ~= "" then
            acc = (acc == "") and part or (acc .. "/" .. part)
            if not isfolder(acc) then
                pcall(makefolder, acc)
            end
        end
    end
    return true
end

function ThemeManager:_ThemesDir()
    return NormalizePath(self.Folder) .. "/themes"
end

function ThemeManager:SetLibrary(lib)
    self.Library = lib
end

function ThemeManager:SetFolder(folder)
    self.Folder = folder or "Uranium"
    self:_EnsureFolders()
end

-- ============================================================================
-- APPLY / SYNC / SERIALIZE
-- ============================================================================
function ThemeManager:_SyncPickersFromLibrary()
    if not self.Library then return end
    self._UpdatingPickers = true
    for key, picker in pairs(self._Pickers) do
        local col = self.Library.Theme[key]
        if col and typeof(col) == "Color3" then
            picker:SetValue(col, true)
        end
    end
    self._UpdatingPickers = false
end

function ThemeManager:_SyncAdvancedControls()
    if not self.Library then return end
    local theme = self.Library.Theme
    local sizes = theme.TextSizes or {}
    local corners = theme.CornerRadii or {}
    local transparency = theme.Transparency or {}
    local animations = theme.Animations or {}
    local custom = theme.Custom or {}
    local values = {
        TextSize = sizes.Default or 12,
        CornerRadius = corners.Default or 10,
        BackgroundTransparency = transparency.Background or 0,
        AnimationsEnabled = animations.Enabled ~= false,
        AnimationSpeed = animations.Speed or 1,
        Font = custom.Font or "Gotham",
    }
    if typeof(values.Font) == "EnumItem" then values.Font = values.Font.Name end
    self._UpdatingAdvanced = true
    for key, control in pairs(self._AdvancedControls or {}) do
        if control and type(control.SetValue) == "function" and values[key] ~= nil then
            pcall(function() control:SetValue(values[key], true) end)
        end
    end
    self._UpdatingAdvanced = false
end

function ThemeManager:ApplyThemeTable(rawTable)
    if not self.Library or type(rawTable) ~= "table" then return false end
    local parsed = {}
    for k, v in pairs(rawTable) do
        if typeof(v) == "Color3" then
            parsed[k] = v
        elseif type(v) == "string" then
            local col = HexToColor(v)
            if col then parsed[k] = col end
        elseif type(v) == "table" and (k == "TextSizes" or k == "CornerRadii" or k == "Transparency" or k == "Animations" or k == "Custom") then
            parsed[k] = table.clone(v)
        end
    end
    self.Library:ApplyTheme(parsed)
    self:_SyncPickersFromLibrary()
    self:_SyncAdvancedControls()
    return true
end

function ThemeManager:ApplyPreset(name)
    local preset = self.Presets[name]
    if not preset then return false end
    self.CurrentPreset = name
    return self:ApplyThemeTable(preset)
end

function ThemeManager:ExportThemeJSON()
    if not self.Library then return "{}" end
    local out = {}
    for _, field in ipairs(self.ThemeFields) do
        local col = self.Library.Theme[field.Key]
        if typeof(col) == "Color3" then
            out[field.Key] = ColorToHex(col)
        end
    end
    for _, key in ipairs({ "TextSizes", "CornerRadii", "Transparency", "Animations" }) do
        local value = self.Library.Theme[key]
        if type(value) == "table" then out[key] = table.clone(value) end
    end
    local custom = self.Library.Theme.Custom
    if type(custom) == "table" then
        local customCopy = table.clone(custom)
        if typeof(customCopy.Font) == "EnumItem" or typeof(customCopy.Font) == "Font" then
            customCopy.Font = tostring(customCopy.Font):gsub("^Enum%.Font%.", "")
        end
        out.Custom = customCopy
    end
    return HttpService:JSONEncode(out)
end

function ThemeManager:ImportThemeJSON(jsonStr)
    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(tostring(jsonStr or ""))
    end)
    if not ok or type(decoded) ~= "table" then
        return false, "Invalid JSON format"
    end
    self:ApplyThemeTable(decoded)
    return true, "Theme imported"
end

-- ============================================================================
-- CUSTOM THEME FILES
-- ============================================================================
function ThemeManager:GetCustomThemes()
    local list = {}
    if not self:_EnsureFolders() then return list end
    local ok, files = pcall(listfiles, self:_ThemesDir())
    if not ok or type(files) ~= "table" then return list end
    for _, file in ipairs(files) do
        local norm = NormalizePath(file)
        local name = norm:match("([^/]+)%.json$")
        if name then
            table.insert(list, name)
        end
    end
    table.sort(list)
    return list
end

function ThemeManager:SaveCustomTheme(name)
    if not HasFS() then return false, "Filesystem API unavailable" end
    name = tostring(name or ""):gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "Enter a theme name" end
    self:_EnsureFolders()
    local path = self:_ThemesDir() .. "/" .. name .. ".json"
    local ok, err = pcall(writefile, path, self:ExportThemeJSON())
    return ok, ok and ("Saved '" .. name .. "'") or tostring(err)
end

function ThemeManager:LoadCustomTheme(name)
    if not HasFS() then return false, "Filesystem API unavailable" end
    local path = self:_ThemesDir() .. "/" .. tostring(name or "") .. ".json"
    if not isfile(path) then return false, "Theme not found" end
    local ok, content = pcall(readfile, path)
    if not ok then return false, "Could not read file" end
    return self:ImportThemeJSON(content)
end

function ThemeManager:DeleteCustomTheme(name)
    if type(delfile) ~= "function" then return false, "delfile unavailable" end
    local path = self:_ThemesDir() .. "/" .. tostring(name or "") .. ".json"
    if not isfile(path) then return false, "Theme not found" end
    local ok = pcall(delfile, path)
    return ok, ok and ("Deleted '" .. name .. "'") or "Delete failed"
end

function ThemeManager:SaveDefault(presetOrCustom, isCustom)
    if not HasFS() then return end
    self:_EnsureFolders()
    local payload = HttpService:JSONEncode({
        Name = presetOrCustom,
        Custom = isCustom == true,
    })
    pcall(writefile, self:_ThemesDir() .. "/_default.txt", payload)
end

function ThemeManager:LoadDefault()
    if not HasFS() then return end
    local path = self:_ThemesDir() .. "/_default.txt"
    if not isfile(path) then return end
    local ok, raw = pcall(readfile, path)
    if not ok then return end
    local decOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if decOk and type(data) == "table" and data.Name then
        if data.Custom then
            self:LoadCustomTheme(data.Name)
        else
            self:ApplyPreset(data.Name)
        end
    end
end

-- ============================================================================
-- UI BUILDER
-- ============================================================================
function ThemeManager:ApplyToTab(tab)
    assert(self.Library, "[ThemeManager] Call SetLibrary() first.")
    assert(tab, "[ThemeManager] Valid tab required.")

    local presetNames = {}
    for name in pairs(self.Presets) do
        table.insert(presetNames, name)
    end
    table.sort(presetNames)

    local sec = tab:AddSection({
        Title = "Theme Studio",
        Subtitle = "Live palette editor & custom presets",
        Icon = "palette",
        Side = "Left",
    })

    -- Preset selector
    sec:AddDropdown({
        Title = "Built-in Preset",
        Values = presetNames,
        Default = self.CurrentPreset,
        Flag = "__ThemePreset",
        Callback = function(selected)
            self:ApplyPreset(selected)
        end,
    })

    sec:AddDivider()

    -- Live Color Pickers
    self._Pickers = {}
    for _, field in ipairs(self.ThemeFields) do
        local picker = sec:AddColorPicker({
            Title = field.Title,
            Default = self.Library.Theme[field.Key] or Color3.fromRGB(255, 255, 255),
            Flag = "__Theme_" .. field.Key,
            Callback = function(col)
                if self._UpdatingPickers then return end
                self.Library:ApplyTheme({ [field.Key] = col })
            end,
        })
        self._Pickers[field.Key] = picker
    end

    sec:AddDivider()

    -- Advanced script UI settings. These controls are optional and only affect theme metadata.
    self._AdvancedControls = {}
    self._UpdatingAdvanced = false
    sec:AddDivider()
    sec:AddParagraph({
        Title = "Advanced Appearance",
        Content = "Fine-tune text size, corner radius, transparency, fonts and animation speed.",
    })

    local themeSizes = self.Library.Theme.TextSizes or {}
    self._AdvancedControls.TextSize = sec:AddNumericInput({
        Title = "Global Text Size",
        Min = 8, Max = 18, Step = 1, Decimals = 0,
        Default = themeSizes.Default or 12,
        Flag = "__ThemeTextSize",
        Callback = function(value)
            if not self._UpdatingAdvanced then self.Library:ApplyTheme({ TextSizes = { Default = value } }) end
        end,
    })

    local themeCorners = self.Library.Theme.CornerRadii or {}
    self._AdvancedControls.CornerRadius = sec:AddNumericInput({
        Title = "Corner Radius",
        Min = 0, Max = 20, Step = 1, Decimals = 0,
        Default = themeCorners.Default or 10,
        Suffix = " px",
        Flag = "__ThemeCornerRadius",
        Callback = function(value)
            if not self._UpdatingAdvanced then self.Library:ApplyTheme({ CornerRadii = { Default = value } }) end
        end,
    })

    local themeTransparency = self.Library.Theme.Transparency or {}
    self._AdvancedControls.BackgroundTransparency = sec:AddNumericInput({
        Title = "Background Transparency",
        Min = 0, Max = 0.5, Step = 0.05, Decimals = 2,
        Default = themeTransparency.Background or 0,
        Flag = "__ThemeBackgroundTransparency",
        Callback = function(value)
            if not self._UpdatingAdvanced then self.Library:ApplyTheme({ Transparency = { Background = value } }) end
        end,
    })

    local animationSettings = self.Library.Theme.Animations or {}
    self._AdvancedControls.AnimationsEnabled = sec:AddToggle({
        Title = "Enable Animations",
        Default = animationSettings.Enabled ~= false,
        Flag = "__ThemeAnimationsEnabled",
        Callback = function(enabled)
            if not self._UpdatingAdvanced then self.Library:ApplyTheme({ Animations = { Enabled = enabled } }) end
        end,
    })

    self._AdvancedControls.AnimationSpeed = sec:AddNumericInput({
        Title = "Animation Speed",
        Min = 0.25, Max = 4, Step = 0.25, Decimals = 2,
        Default = animationSettings.Speed or 1,
        Flag = "__ThemeAnimationSpeed",
        Callback = function(value)
            if not self._UpdatingAdvanced then self.Library:ApplyTheme({ Animations = { Speed = value } }) end
        end,
    })

    local fontChoices = { "Gotham", "GothamMedium", "GothamBold", "Code", "RobotoMono", "Arial" }
    local currentFont = (self.Library.Theme.Custom and self.Library.Theme.Custom.Font) or "Gotham"
    if typeof(currentFont) == "EnumItem" then currentFont = currentFont.Name end
    self._AdvancedControls.Font = sec:AddDropdown({
        Title = "Interface Font",
        Values = fontChoices,
        Default = tostring(currentFont),
        Flag = "__ThemeFont",
        Callback = function(fontName)
            if not self._UpdatingAdvanced then self.Library:ApplyTheme({ Custom = { Font = fontName } }) end
        end,
    })

    -- Custom Theme File Management
    local themeNameInput = sec:AddInput({
        Title = "Custom Name",
        Placeholder = "my-theme",
        Flag = "__ThemeCustomName",
    })

    local customDropdown = sec:AddDropdown({
        Title = "Saved Themes",
        Values = self:GetCustomThemes(),
        Flag = "__ThemeCustomList",
    })

    sec:AddButton({
        Title = "Save Custom Theme",
        Icon = "save",
        Style = "Primary",
        Callback = function()
            local ok, msg = self:SaveCustomTheme(themeNameInput:GetValue())
            customDropdown:SetValues(self:GetCustomThemes())
            self.Library:Notify({
                Title = "Theme Manager",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddButton({
        Title = "Load Selected Theme",
        Icon = "folder",
        Style = "Secondary",
        Callback = function()
            local chosen = customDropdown:GetValue()
            local ok, msg = self:LoadCustomTheme(chosen)
            self.Library:Notify({
                Title = "Theme Manager",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddButton({
        Title = "Set as Default Theme",
        Icon = "star",
        Style = "Secondary",
        Callback = function()
            local chosen = customDropdown:GetValue()
            if chosen and chosen ~= "" then
                self:SaveDefault(chosen, true)
                self.Library:Notify({ Title = "Theme Manager", Content = "Default set to " .. chosen, Type = "Success", Duration = 2.5 })
            else
                self:SaveDefault(self.CurrentPreset, false)
                self.Library:Notify({ Title = "Theme Manager", Content = "Default set to " .. self.CurrentPreset, Type = "Success", Duration = 2.5 })
            end
        end,
    })

    sec:AddButton({
        Title = "Delete Selected Theme",
        Icon = "trash-2",
        Style = "Danger",
        Callback = function()
            local ok, msg = self:DeleteCustomTheme(customDropdown:GetValue())
            customDropdown:SetValues(self:GetCustomThemes())
            self.Library:Notify({
                Title = "Theme Manager",
                Content = msg,
                Type = ok and "Warning" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddDivider()

    -- Share via Clipboard (Export / Import)
    local importBox = sec:AddInput({
        Title = "Import JSON",
        Placeholder = '{"Accent":"#A3E635",...}',
        Flag = "__ThemeImportBox",
    })

    sec:AddButton({
        Title = "Copy Theme JSON",
        Icon = "copy",
        Style = "Secondary",
        Callback = function()
            local json = self:ExportThemeJSON()
            if setclipboard then
                pcall(setclipboard, json)
                self.Library:Notify({ Title = "Theme Exported", Content = "Theme JSON copied to clipboard.", Type = "Success", Duration = 2.5 })
            else
                importBox:SetValue(json, true)
                self.Library:Notify({ Title = "Theme Exported", Content = "Clipboard unavailable; placed in input box.", Type = "Info", Duration = 3 })
            end
        end,
    })

    sec:AddButton({
        Title = "Import Theme JSON",
        Icon = "download",
        Style = "Secondary",
        Callback = function()
            local ok, msg = self:ImportThemeJSON(importBox:GetValue())
            self.Library:Notify({
                Title = "Theme Import",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 2.5,
            })
        end,
    })

    self:LoadDefault()
end

return ThemeManager
