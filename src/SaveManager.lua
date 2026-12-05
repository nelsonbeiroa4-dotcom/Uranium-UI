--[[
    Uranium UI - SaveManager v3.0
    JSON persistence, Autoload, Flag Filtering & Clipboard Import/Export
]]

local HttpService = game:GetService("HttpService")

local SaveManager = {
    Library = nil,
    Folder = "Uranium/Configs",
    Ignore = {},
    _Version = 3,
    _HistoryLimit = 20,
    Migrations = {},
}

-- ============================================================================
-- HELPERS
-- ============================================================================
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

local function SanitizeName(value)
    return tostring(value or ""):gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
end

function SaveManager:_EnsureFolders()
    if not HasFS() then return false end
    local parts = string.split(NormalizePath(self.Folder) .. "/settings", "/")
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

function SaveManager:_SettingsDir()
    return NormalizePath(self.Folder) .. "/settings"
end

function SaveManager:_EnsureDirectory(path)
    if type(makefolder) ~= "function" or type(isfolder) ~= "function" then return false end
    local normalized = NormalizePath(path)
    local current = ""
    for _, part in ipairs(string.split(normalized, "/")) do
        if part ~= "" then
            current = current == "" and part or (current .. "/" .. part)
            if not isfolder(current) then
                local ok = pcall(makefolder, current)
                if not ok then return false end
            end
        end
    end
    return true
end

function SaveManager:_HistoryDir(name)
    return self:_SettingsDir() .. "/history/" .. SanitizeName(name)
end

function SaveManager:SetHistoryLimit(value)
    self._HistoryLimit = math.clamp(tonumber(value) or 20, 1, 100)
    return self._HistoryLimit
end

function SaveManager:CreateSnapshot(name, raw)
    if not HasFS() then return false, "Filesystem API unavailable" end
    name = SanitizeName(name)
    if name == "" then return false, "Invalid profile name" end
    local folder = self:_HistoryDir(name)
    if not self:_EnsureDirectory(folder) then return false, "Could not create history folder" end
    local snapshotId = os.date("%Y%m%d_%H%M%S") .. "_" .. tostring(math.random(1000, 9999))
    local path = folder .. "/" .. snapshotId .. ".json"
    local payload = raw or self:ExportJSON()
    local ok, err = pcall(writefile, path, payload)
    if not ok then return false, tostring(err) end
    if type(delfile) == "function" then
        local history = self:GetHistory(name)
        local limit = math.clamp(tonumber(self._HistoryLimit) or 20, 1, 100)
        for index = limit + 1, #history do
            pcall(delfile, folder .. "/" .. history[index] .. ".json")
        end
    end
    return true, snapshotId
end

function SaveManager:GetHistory(name)
    local history = {}
    if not HasFS() then return history end
    local folder = self:_HistoryDir(name)
    if not isfolder(folder) then return history end
    local ok, files = pcall(listfiles, folder)
    if not ok or type(files) ~= "table" then return history end
    for _, file in ipairs(files) do
        local normalized = NormalizePath(file)
        local id = normalized:match("([^/]+)%.json$")
        if id then table.insert(history, id) end
    end
    table.sort(history, function(a, b) return a > b end)
    return history
end

function SaveManager:RestoreHistory(name, snapshotId)
    if not HasFS() then return false, "Filesystem API unavailable" end
    name = SanitizeName(name)
    snapshotId = tostring(snapshotId or ""):gsub("[^%w%-%_]", "")
    if name == "" or snapshotId == "" then return false, "Invalid profile or snapshot" end
    local path = self:_HistoryDir(name) .. "/" .. snapshotId .. ".json"
    if not isfile(path) then return false, "Snapshot not found" end
    local ok, raw = pcall(readfile, path)
    if not ok then return false, "Could not read snapshot" end
    local settingsPath = self:_SettingsDir() .. "/" .. name .. ".json"
    if isfile(settingsPath) then
        local currentOk, current = pcall(readfile, settingsPath)
        if currentOk and current then self:CreateSnapshot(name, current) end
    end
    local importOk, importMessage = self:ImportJSON(raw)
    if not importOk then return false, importMessage end
    local writeOk, writeError = pcall(writefile, settingsPath, raw)
    if not writeOk then return false, "Could not restore snapshot file: " .. tostring(writeError) end
    return true, importMessage
end

function SaveManager:CompareJSON(firstJson, secondJson)
    local okA, first = pcall(HttpService.JSONDecode, HttpService, tostring(firstJson or ""))
    local okB, second = pcall(HttpService.JSONDecode, HttpService, tostring(secondJson or ""))
    if not okA or not okB or type(first) ~= "table" or type(second) ~= "table" then
        return false, "Invalid config JSON"
    end
    first.flags = type(first.flags) == "table" and first.flags or {}
    second.flags = type(second.flags) == "table" and second.flags or {}
    local diff = { Added = {}, Removed = {}, Changed = {} }
    local function deepEqual(a, b)
        if a == b then return true end
        if type(a) ~= type(b) or type(a) ~= "table" then return false end
        for key, value in pairs(a) do
            if not deepEqual(value, b[key]) then return false end
        end
        for key in pairs(b) do
            if a[key] == nil then return false end
        end
        return true
    end
    for flag, value in pairs(second.flags) do
        if first.flags[flag] == nil then
            table.insert(diff.Added, flag)
        elseif not deepEqual(first.flags[flag], value) then
            table.insert(diff.Changed, flag)
        end
    end
    for flag in pairs(first.flags) do
        if second.flags[flag] == nil then table.insert(diff.Removed, flag) end
    end
    table.sort(diff.Added); table.sort(diff.Removed); table.sort(diff.Changed)
    return true, diff
end

function SaveManager:CompareConfigs(firstName, secondName)
    if not HasFS() then return false, "Filesystem API unavailable" end
    firstName, secondName = SanitizeName(firstName), SanitizeName(secondName)
    if firstName == "" or secondName == "" then return false, "Invalid config name" end
    local firstPath = self:_SettingsDir() .. "/" .. firstName .. ".json"
    local secondPath = self:_SettingsDir() .. "/" .. secondName .. ".json"
    if not isfile(firstPath) or not isfile(secondPath) then return false, "Config not found" end
    local okA, first = pcall(readfile, firstPath)
    local okB, second = pcall(readfile, secondPath)
    if not okA or not okB then return false, "Could not read config files" end
    return self:CompareJSON(first, second)
end

function SaveManager:StartAutosave(interval, name, window, onSave)
    if not HasFS() then return nil, "Filesystem API unavailable" end
    local seconds = math.max(5, tonumber(interval) or 60)
    local handle = { Running = true, Interval = seconds, Name = name or "autosave" }
    function handle:Stop()
        self.Running = false
    end
    task.spawn(function()
        while handle.Running do
            task.wait(seconds)
            if not handle.Running then break end
            local ok, message = SaveManager:Save(handle.Name)
            if type(onSave) == "function" then
                pcall(onSave, ok, message)
            end
        end
    end)
    if window and type(window.OnUnload) == "function" then
        window:OnUnload(function() handle:Stop() end)
    end
    return handle
end

function SaveManager:SetLibrary(lib)
    self.Library = lib
end

function SaveManager:RegisterMigration(fromVersion, migrator)
    local version = tonumber(fromVersion)
    assert(version and version >= 1, "Migration version must be a positive number")
    assert(type(migrator) == "function", "Migration callback must be a function")
    self.Migrations[version] = migrator
end

function SaveManager:MigratePayload(payload)
    if type(payload) ~= "table" then return false, "Invalid config payload" end
    payload.flags = type(payload.flags) == "table" and payload.flags or {}
    local version = math.max(1, tonumber(payload.version) or 1)
    if version > self._Version then
        return false, "Config was created by a newer SaveManager version"
    end
    local migrated = 0
    while version < self._Version do
        local migrator = self.Migrations[version]
        if migrator then
            local ok, result = pcall(migrator, payload)
            if not ok then
                return false, "Migration from version " .. tostring(version) .. " failed: " .. tostring(result)
            end
            if type(result) == "table" then payload = result end
        end
        version += 1
        payload.version = version
        migrated += 1
    end
    return true, payload, migrated
end

SaveManager:RegisterMigration(1, function(payload)
    payload.flags = type(payload.flags) == "table" and payload.flags or {}
    if type(payload.settings) == "table" then
        for key, value in pairs(payload.settings) do
            if payload.flags[key] == nil then payload.flags[key] = value end
        end
        payload.settings = nil
    end
    return payload
end)

SaveManager:RegisterMigration(2, function(payload)
    payload.flags = type(payload.flags) == "table" and payload.flags or {}
    for _, entry in pairs(payload.flags) do
        if type(entry) == "table" and entry.type == "Textbox" then entry.type = "Input" end
    end
    return payload
end)

function SaveManager:SetFolder(folder)
    self.Folder = folder or "Uranium/Configs"
    self:_EnsureFolders()
end

function SaveManager:SetIgnoreIndexes(list)
    for _, flag in ipairs(list or {}) do
        self.Ignore[flag] = true
    end
end

function SaveManager:IgnoreThemeSettings()
    self:SetIgnoreIndexes({
        "__ThemePreset",
        "__ThemeTextSize",
        "__ThemeCornerRadius",
        "__ThemeBackgroundTransparency",
        "__ThemeAnimationsEnabled",
        "__ThemeAnimationSpeed",
        "__ThemeFont",
        "__ThemeCustomName",
        "__ThemeCustomList",
        "__ThemeImportBox",
        "__Theme_Accent",
        "__Theme_WindowBg",
        "__Theme_SidebarBg",
        "__Theme_CardBg",
        "__Theme_ElementBg",
        "__Theme_CardStroke",
        "__Theme_TextPrimary",
        "__Theme_TextSecondary",
        "__ConfigName",
        "__ConfigList",
        "__ConfigImportBox",
    })
end

-- ============================================================================
-- SERIALIZATION (Export / Import Engine)
-- ============================================================================
local function SerializeFlag(obj)
    local t = obj.Type
    if t == "Toggle" or t == "Slider" or t == "Input" or t == "TextArea" or t == "NumericInput"
        or t == "SearchBox" or t == "RadioGroup" or t == "SegmentedControl" or t == "TreeView" then
        return { type = t, value = obj:GetValue() }
    elseif t == "Dropdown" then
        if obj.Multi then
            local selected = {}
            local val = obj:GetValue()
            if type(val) == "table" then
                for k, v in pairs(val) do
                    if v == true then
                        table.insert(selected, k)
                    end
                end
            end
            return { type = "Dropdown", multi = true, value = selected }
        else
            return { type = "Dropdown", multi = false, value = obj:GetValue() }
        end
    elseif t == "ColorPicker" then
        local c = obj:GetValue()
        if typeof(c) == "Color3" then
            return {
                type = "ColorPicker",
                r = math.floor(c.R * 255 + 0.5),
                g = math.floor(c.G * 255 + 0.5),
                b = math.floor(c.B * 255 + 0.5),
            }
        end
    elseif t == "Keybind" then
        local key = obj.Value
        if typeof(key) == "EnumItem" then
            return {
                type = "Keybind",
                enumType = tostring(key.EnumType),
                name = key.Name,
            }
        else
            return { type = "Keybind", name = "None" }
        end
    end
    return nil
end

local function DeserializeFlag(obj, data)
    if type(data) ~= "table" then return end
    local t = obj.Type
    if t == "Toggle" or t == "Slider" or t == "Input" or t == "TextArea" or t == "NumericInput"
        or t == "SearchBox" or t == "RadioGroup" or t == "SegmentedControl" or t == "TreeView" then
        obj:SetValue(data.value)
    elseif t == "Dropdown" then
        obj:SetValue(data.value)
    elseif t == "ColorPicker" then
        if data.r and data.g and data.b then
            obj:SetValue(Color3.fromRGB(data.r, data.g, data.b))
        end
    elseif t == "Keybind" then
        if data.name == "None" or not data.name then
            obj:SetKey(nil)
        elseif data.enumType == "Enum.KeyCode" and Enum.KeyCode[data.name] then
            obj:SetKey(Enum.KeyCode[data.name])
        elseif data.enumType == "Enum.UserInputType" and Enum.UserInputType[data.name] then
            obj:SetKey(Enum.UserInputType[data.name])
        end
    end
end

function SaveManager:ExportJSON()
    assert(self.Library, "[SaveManager] Call SetLibrary() first.")
    local payload = {
        version = self._Version,
        placeId = game.PlaceId,
        flags = {},
    }
    for flagName, obj in pairs(self.Library.Flags) do
        if not self.Ignore[flagName] and type(obj) == "table" and obj.Type then
            local serialized = SerializeFlag(obj)
            if serialized then
                payload.flags[flagName] = serialized
            end
        end
    end
    return HttpService:JSONEncode(payload)
end

function SaveManager:ImportJSON(jsonStr)
    assert(self.Library, "[SaveManager] Call SetLibrary() first.")
    local raw = tostring(jsonStr or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if raw == "" then
        return false, "Paste a config JSON string first"
    end

    local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
    if not ok or type(decoded) ~= "table" or type(decoded.flags) ~= "table" then
        return false, "Invalid Uranium config string"
    end

    local migrated, migratedPayload, migrationCount = self:MigratePayload(decoded)
    if not migrated then return false, migratedPayload end
    decoded = migratedPayload

    local applied = 0
    for flagName, data in pairs(decoded.flags) do
        if not self.Ignore[flagName] then
            local obj = self.Library.Flags[flagName]
            if obj then
                local stepOk = pcall(DeserializeFlag, obj, data)
                if stepOk then applied += 1 end
            end
        end
    end

    local suffix = migrationCount and migrationCount > 0 and ("; upgraded config through version " .. tostring(self._Version)) or ""
    return true, string.format("Imported %d settings%s", applied, suffix)
end

-- ============================================================================
-- FILE OPERATIONS
-- ============================================================================
function SaveManager:RefreshConfigList()
    local list = {}
    if not self:_EnsureFolders() then return list end
    local ok, files = pcall(listfiles, self:_SettingsDir())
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

function SaveManager:Save(name)
    if not HasFS() then return false, "Filesystem API unavailable" end
    name = SanitizeName(name)
    if name == "" then return false, "Enter a valid config name" end
    self:_EnsureFolders()
    local path = self:_SettingsDir() .. "/" .. name .. ".json"
    if isfile(path) then
        local previousOk, previous = pcall(readfile, path)
        if previousOk and type(previous) == "string" then
            self:CreateSnapshot(name, previous)
        end
    end
    local ok, err = pcall(writefile, path, self:ExportJSON())
    return ok, ok and ("Saved config '" .. name .. "'") or tostring(err)
end

function SaveManager:Load(name)
    if not HasFS() then return false, "Filesystem API unavailable" end
    name = SanitizeName(name)
    if name == "" then return false, "Select a config first" end
    local path = self:_SettingsDir() .. "/" .. name .. ".json"
    if not isfile(path) then return false, "Config file not found" end
    local ok, raw = pcall(readfile, path)
    if not ok then return false, "Could not read config" end
    local impOk, msg = self:ImportJSON(raw)
    return impOk, impOk and ("Loaded '" .. name .. "' (" .. msg .. ")") or msg
end

function SaveManager:Delete(name)
    if type(delfile) ~= "function" then return false, "delfile unavailable" end
    name = SanitizeName(name)
    if name == "" then return false, "Select a config first" end
    local path = self:_SettingsDir() .. "/" .. name .. ".json"
    if not isfile(path) then return false, "Config not found" end
    local ok = pcall(delfile, path)
    return ok, ok and ("Deleted '" .. name .. "'") or "Delete failed"
end

function SaveManager:SetAutoload(name)
    if not HasFS() then return false, "Filesystem API unavailable" end
    self:_EnsureFolders()
    local path = self:_SettingsDir() .. "/_autoload.txt"
    if not name or name == "" then
        if type(delfile) == "function" and isfile(path) then
            pcall(delfile, path)
        end
        return true, "Autoload cleared"
    end
    name = SanitizeName(name)
    if name == "" then return false, "Invalid config name" end
    local ok = pcall(writefile, path, name)
    return ok, ok and ("Autoload set to '" .. name .. "'") or "Failed to set autoload"
end

function SaveManager:GetAutoloadName()
    if not HasFS() then return "None" end
    local path = self:_SettingsDir() .. "/_autoload.txt"
    if isfile(path) then
        local ok, name = pcall(readfile, path)
        if ok and name and name ~= "" then
            return name
        end
    end
    return "None"
end

function SaveManager:LoadAutoloadConfig()
    local name = self:GetAutoloadName()
    if name ~= "None" then
        local ok, msg = self:Load(name)
        if self.Library then
            self.Library:Notify({
                Title = "Autoload Config",
                Content = msg,
                Type = ok and "Success" or "Warning",
                Duration = 3,
            })
        end
    end
end

-- ============================================================================
-- UI BUILDER
-- ============================================================================
function SaveManager:BuildConfigSection(tab)
    assert(self.Library, "[SaveManager] Call SetLibrary() first.")
    assert(tab, "[SaveManager] Valid tab required.")

    local sec = tab:AddSection({
        Title = "Configuration",
        Subtitle = "Save profiles, autoload & JSON transfer",
        Icon = "save",
        Side = "Right",
    })

    local nameInput = sec:AddInput({
        Title = "Config Name",
        Placeholder = "default",
        Flag = "__ConfigName",
    })

    local configList = sec:AddDropdown({
        Title = "Saved Configs",
        Values = self:RefreshConfigList(),
        Flag = "__ConfigList",
    })

    local autoloadLbl = sec:AddLabel("Current Autoload: " .. self:GetAutoloadName())

    sec:AddButton({
        Title = "Create / Overwrite Config",
        Icon = "save",
        Style = "Primary",
        Callback = function()
            local target = nameInput:GetValue()
            if target == "" then target = configList:GetValue() end
            local ok, msg = self:Save(target)
            configList:SetValues(self:RefreshConfigList())
            self.Library:Notify({
                Title = "Save Manager",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddButton({
        Title = "Load Selected Config",
        Icon = "folder-open",
        Style = "Secondary",
        Callback = function()
            local ok, msg = self:Load(configList:GetValue())
            self.Library:Notify({
                Title = "Save Manager",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddButton({
        Title = "Set Selected as Autoload",
        Icon = "zap",
        Style = "Secondary",
        Callback = function()
            local chosen = configList:GetValue()
            local ok, msg = self:SetAutoload(chosen)
            autoloadLbl:SetText("Current Autoload: " .. self:GetAutoloadName())
            self.Library:Notify({
                Title = "Save Manager",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddButton({
        Title = "Refresh List",
        Icon = "refresh-cw",
        Style = "Secondary",
        Callback = function()
            configList:SetValues(self:RefreshConfigList())
            self.Library:Notify({ Title = "Save Manager", Content = "Config list updated.", Type = "Info", Duration = 2 })
        end,
    })

    sec:AddButton({
        Title = "Delete Selected Config",
        Icon = "trash-2",
        Style = "Danger",
        Callback = function()
            local ok, msg = self:Delete(configList:GetValue())
            configList:SetValues(self:RefreshConfigList())
            self.Library:Notify({
                Title = "Save Manager",
                Content = msg,
                Type = ok and "Warning" or "Error",
                Duration = 2.5,
            })
        end,
    })

    sec:AddDivider()

    -- Import / Export Block
    local transferInput = sec:AddInput({
        Title = "Config JSON",
        Placeholder = "Paste exported config string...",
        Flag = "__ConfigImportBox",
    })

    sec:AddButton({
        Title = "Export Config to Clipboard",
        Icon = "copy",
        Style = "Secondary",
        Callback = function()
            local json = self:ExportJSON()
            if setclipboard then
                pcall(setclipboard, json)
                self.Library:Notify({
                    Title = "Config Exported",
                    Content = "Config JSON copied to clipboard.",
                    Type = "Success",
                    Duration = 2.5,
                })
            else
                transferInput:SetValue(json, true)
                self.Library:Notify({
                    Title = "Config Exported",
                    Content = "Clipboard unavailable; pasted into field.",
                    Type = "Info",
                    Duration = 3,
                })
            end
        end,
    })

    sec:AddButton({
        Title = "Import Config from Field",
        Icon = "upload",
        Style = "Secondary",
        Callback = function()
            local ok, msg = self:ImportJSON(transferInput:GetValue())
            self.Library:Notify({
                Title = "Config Import",
                Content = msg,
                Type = ok and "Success" or "Error",
                Duration = 3,
            })
        end,
    })
end

return SaveManager
