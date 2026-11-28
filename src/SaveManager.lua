--[[
    Uranium SaveManager
    Obsidian-style Config Manager (Save, Load, Overwrite, Delete, Autoload)
]]

local HttpService = game:GetService("HttpService")

local SaveManager = {
    Folder = "Uranium",
    Library = nil,
    Ignore = {},
    AutoloadLabel = nil,
}

local function HasFS()
    return isfolder and makefolder and isfile and writefile and readfile and listfiles and delfile
end

local function Color3ToHex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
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

function SaveManager:SetLibrary(lib)
    self.Library = lib
end

function SaveManager:SetFolder(folder)
    self.Folder = tostring(folder or "Uranium")
    self:BuildFolderTree()
end

function SaveManager:SetIgnoreIndexes(list)
    for _, flag in ipairs(list or {}) do
        self.Ignore[flag] = true
    end
end

function SaveManager:IgnoreThemeSettings()
    self:SetIgnoreIndexes({
        "Theme_List",
        "Theme_Accent",
        "Theme_WindowBg",
        "Theme_SidebarBg",
        "Theme_CardBg",
        "Theme_ElementBg",
        "Theme_CardStroke",
        "Theme_TextPrimary",
        "Theme_CustomName",
        "SaveManager_ConfigName",
        "SaveManager_ConfigList",
    })
end

function SaveManager:BuildFolderTree()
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

function SaveManager:RefreshConfigList()
    local list = {}
    if not HasFS() then return list end
    self:BuildFolderTree()
    local ok, files = pcall(listfiles, self.Folder .. "/settings")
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

function SaveManager:Save(name)
    if not self.Library then return false, "Library not set" end
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "Config name cannot be empty" end
    if not HasFS() then return false, "Executor filesystem unavailable" end

    self:BuildFolderTree()
    local data = { objects = {} }

    for flag, obj in pairs(self.Library.Flags) do
        if not self.Ignore[flag] and type(obj) == "table" and obj.Type then
            if obj.Type == "Toggle" then
                data.objects[flag] = { type = "Toggle", value = obj.Value == true }
            elseif obj.Type == "Slider" then
                data.objects[flag] = { type = "Slider", value = obj.Value }
            elseif obj.Type == "Dropdown" then
                data.objects[flag] = { type = "Dropdown", multi = obj.Multi == true, value = obj.Value }
            elseif obj.Type == "Input" then
                data.objects[flag] = { type = "Input", value = tostring(obj.Value or "") }
            elseif obj.Type == "ColorPicker" and typeof(obj.Value) == "Color3" then
                data.objects[flag] = { type = "ColorPicker", value = Color3ToHex(obj.Value) }
            elseif obj.Type == "Keybind" then
                local enumType, enumName = nil, nil
                if typeof(obj.Value) == "EnumItem" then
                    enumType = tostring(obj.Value.EnumType)
                    enumName = obj.Value.Name
                end
                data.objects[flag] = { type = "Keybind", enumType = enumType, name = enumName }
            end
        end
    end

    local ok, err = pcall(function()
        writefile(self.Folder .. "/settings/" .. name .. ".json", HttpService:JSONEncode(data))
    end)
    return ok, err
end

function SaveManager:Load(name)
    if not self.Library then return false, "Library not set" end
    if not name or name == "" then return false, "No config selected" end
    if not HasFS() then return false, "Executor filesystem unavailable" end

    local filePath = self.Folder .. "/settings/" .. tostring(name) .. ".json"
    if not isfile(filePath) then return false, "Config file does not exist" end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(readfile(filePath))
    end)
    if not ok or type(decoded) ~= "table" or type(decoded.objects) ~= "table" then
        return false, "Corrupted config JSON"
    end

    for flag, entry in pairs(decoded.objects) do
        local obj = self.Library.Flags[flag]
        if obj and not self.Ignore[flag] then
            if entry.type == "Toggle" or entry.type == "Slider" or entry.type == "Dropdown" or entry.type == "Input" then
                if obj.SetValue then
                    pcall(obj.SetValue, obj, entry.value)
                end
            elseif entry.type == "ColorPicker" then
                local col = HexToColor3(entry.value)
                if col and obj.SetValue then
                    pcall(obj.SetValue, obj, col)
                end
            elseif entry.type == "Keybind" then
                local resolvedKey = nil
                if entry.enumType == "KeyCode" and entry.name then
                    resolvedKey = Enum.KeyCode[entry.name]
                elseif entry.enumType == "UserInputType" and entry.name then
                    resolvedKey = Enum.UserInputType[entry.name]
                end
                if obj.SetKey then
                    pcall(obj.SetKey, obj, resolvedKey)
                end
            end
        end
    end

    return true
end

function SaveManager:Delete(name)
    if not name or name == "" then return false, "No config selected" end
    if not HasFS() then return false, "Executor filesystem unavailable" end

    local filePath = self.Folder .. "/settings/" .. tostring(name) .. ".json"
    if isfile(filePath) then
        pcall(delfile, filePath)
        return true
    end
    return false, "Config file not found"
end

function SaveManager:GetAutoloadName()
    if not HasFS() then return "None" end
    local path = self.Folder .. "/settings/autoload.txt"
    if isfile(path) then
        local ok, txt = pcall(readfile, path)
        if ok and txt and txt ~= "" then
            return txt:gsub("^%s+", ""):gsub("%s+$", "")
        end
    end
    return "None"
end

function SaveManager:LoadAutoloadConfig()
    local name = self:GetAutoloadName()
    if name ~= "None" then
        local ok = self:Load(name)
        if ok and self.Library then
            self.Library:Notify({
                Title = "Autoloaded Config",
                Content = "Loaded '" .. name .. "' automatically.",
                Type = "Success",
                Duration = 2.5,
            })
        end
    end
end

function SaveManager:BuildConfigSection(tab)
    assert(self.Library, "SaveManager:SetLibrary(Uranium) must be called first.")

    local sec = tab:AddSection({
        Title = "Configuration",
        Subtitle = "Save, load & autoload script configs",
        Icon = "save",
        Side = "Right",
    })

    local nameInput = sec:AddInput({
        Title = "Config Name",
        Placeholder = "default",
        Flag = "SaveManager_ConfigName",
    })

    sec:AddButton({
        Title = "Create Config",
        Icon = "plus",
        Style = "Primary",
        Callback = function()
            local cfgName = nameInput:GetValue()
            local ok, err = self:Save(cfgName)
            if ok then
                local dd = self.Library.Flags["SaveManager_ConfigList"]
                if dd then
                    dd:SetValues(self:RefreshConfigList())
                    dd:SetValue(cfgName, true)
                end
                self.Library:Notify({ Title = "Config Created", Content = "Saved '" .. cfgName .. "'.", Type = "Success", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Error", Content = tostring(err), Type = "Error", Duration = 3 })
            end
        end,
    })

    sec:AddDivider()

    local listDropdown = sec:AddDropdown({
        Title = "Config List",
        Values = self:RefreshConfigList(),
        Flag = "SaveManager_ConfigList",
    })

    sec:AddButton({
        Title = "Load Config",
        Icon = "download",
        Style = "Secondary",
        Callback = function()
            local chosen = listDropdown:GetValue()
            local ok, err = self:Load(chosen)
            if ok then
                self.Library:Notify({ Title = "Config Loaded", Content = "Applied '" .. tostring(chosen) .. "'.", Type = "Success", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Load Failed", Content = tostring(err), Type = "Error", Duration = 3 })
            end
        end,
    })

    sec:AddButton({
        Title = "Overwrite Config",
        Icon = "save",
        Style = "Secondary",
        Callback = function()
            local chosen = listDropdown:GetValue()
            local ok, err = self:Save(chosen)
            if ok then
                self.Library:Notify({ Title = "Config Overwritten", Content = "Updated '" .. tostring(chosen) .. "'.", Type = "Success", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Save Failed", Content = tostring(err), Type = "Error", Duration = 3 })
            end
        end,
    })

    sec:AddButton({
        Title = "Refresh List",
        Icon = "refresh-cw",
        Style = "Secondary",
        Callback = function()
            listDropdown:SetValues(self:RefreshConfigList())
        end,
    })

    sec:AddButton({
        Title = "Set as Autoload",
        Icon = "check-circle",
        Style = "Secondary",
        Callback = function()
            local chosen = listDropdown:GetValue()
            if not chosen or chosen == "" then
                self.Library:Notify({ Title = "No Selection", Content = "Select a config first.", Type = "Warning", Duration = 2.5 })
                return
            end
            if HasFS() then
                self:BuildFolderTree()
                pcall(writefile, self.Folder .. "/settings/autoload.txt", tostring(chosen))
                if self.AutoloadLabel then
                    self.AutoloadLabel:SetText("Current autoload config: " .. tostring(chosen))
                end
                self.Library:Notify({ Title = "Autoload Set", Content = "'" .. tostring(chosen) .. "' set as autoload.", Type = "Success", Duration = 2.5 })
            end
        end,
    })

    sec:AddButton({
        Title = "Delete Config",
        Icon = "trash-2",
        Style = "Danger",
        Callback = function()
            local chosen = listDropdown:GetValue()
            local ok, err = self:Delete(chosen)
            if ok then
                listDropdown:SetValues(self:RefreshConfigList())
                listDropdown:SetValue(nil, true)
                self.Library:Notify({ Title = "Config Deleted", Content = "Deleted '" .. tostring(chosen) .. "'.", Type = "Info", Duration = 2.5 })
            else
                self.Library:Notify({ Title = "Delete Failed", Content = tostring(err), Type = "Warning", Duration = 2.5 })
            end
        end,
    })

    self.AutoloadLabel = sec:AddLabel("Current autoload config: " .. self:GetAutoloadName())
    return sec
end

return SaveManager
