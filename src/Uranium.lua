--[[
    Uranium UI Library v2.7.0
    Aesthetic: Dark Bento Dashboard + Uranium Lime Glow
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local CoreGui = game:GetService("CoreGui")
local TextService = game:GetService("TextService")

local LocalPlayer = Players.LocalPlayer

-- Clean up previous Uranium instance on re-execution
local GlobalEnv = (getgenv and getgenv()) or _G
if GlobalEnv.__URANIUM_ACTIVE and type(GlobalEnv.__URANIUM_ACTIVE.Unload) == "function" then
    pcall(function()
        GlobalEnv.__URANIUM_ACTIVE:Unload()
    end)
end

local Uranium = {
    Version = "2.7.0",
    Flags = {},
    _ThemeBindings = {},
    Metrics = {
        CallbackCalls = 0,
        CallbackErrors = 0,
        TotalCallbackTime = 0,
        MaxCallbackTime = 0,
        LastError = nil,
    },
    Theme = {
        WindowBg       = Color3.fromRGB(13, 15, 13),
        WindowStroke   = Color3.fromRGB(34, 38, 34),
        SidebarBg      = Color3.fromRGB(22, 24, 22),
        SidebarStroke  = Color3.fromRGB(35, 39, 35),
        CardBg         = Color3.fromRGB(22, 24, 22),
        CardHover      = Color3.fromRGB(27, 30, 27),
        CardStroke     = Color3.fromRGB(37, 41, 37),
        ElementBg      = Color3.fromRGB(29, 32, 29),
        ElementHover   = Color3.fromRGB(37, 41, 37),
        ElementStroke  = Color3.fromRGB(46, 51, 46),
        InputBg        = Color3.fromRGB(17, 19, 17),
        ActiveTabBg    = Color3.fromRGB(246, 248, 246),
        ActiveTabText  = Color3.fromRGB(15, 17, 15),
        TextPrimary    = Color3.fromRGB(244, 247, 244),
        TextSecondary  = Color3.fromRGB(176, 182, 176),
        TextMuted      = Color3.fromRGB(132, 138, 132),
        Accent         = Color3.fromRGB(163, 230, 53),
        AccentGlow     = Color3.fromRGB(142, 206, 42),
        AccentDark     = Color3.fromRGB(52, 72, 22),
        Positive       = Color3.fromRGB(156, 226, 62),
        Negative       = Color3.fromRGB(239, 83, 80),
        Warning        = Color3.fromRGB(245, 184, 65),
    },
    Fonts = {
        Bold    = Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Bold),
        Medium  = Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Medium),
        Regular = Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Regular),
    },
}


-- ============================================================================
-- RUNTIME SERVICES: EVENTS, STATE, CALLBACK SAFETY AND CONNECTION LIFECYCLE
-- ============================================================================
Uranium.Debug = false
Uranium._Signals = {}

local function CreateSignal(signalName)
    local signal = {
        Name = signalName or "Signal",
        _Listeners = {},
        _Destroyed = false,
    }

    function signal:Connect(callback)
        if self._Destroyed or type(callback) ~= "function" then
            return nil
        end

        local listener = { Callback = callback, Connected = true }
        table.insert(self._Listeners, listener)

        local connection = { Connected = true }
        function connection:Disconnect()
            if not self.Connected then return end
            self.Connected = false
            listener.Connected = false
        end
        return connection
    end

    function signal:Fire(...)
        if self._Destroyed then return end
        local args = table.pack(...)
        local snapshot = table.clone(self._Listeners)

        for _, listener in ipairs(snapshot) do
            if listener.Connected then
                local ok, err = xpcall(function()
                    listener.Callback(table.unpack(args, 1, args.n))
                end, function(message)
                    if debug and debug.traceback then
                        return debug.traceback(tostring(message), 2)
                    end
                    return tostring(message)
                end)
                
                if not ok then
                    warn("[Uranium] " .. self.Name .. " listener failed: " .. tostring(err))
                end
            end
        end

        local alive = {}
        for _, listener in ipairs(self._Listeners) do
            if listener.Connected then
                table.insert(alive, listener)
            end
        end
        self._Listeners = alive
    end

    function signal:Destroy()
        if self._Destroyed then return end
        self._Destroyed = true
        for _, listener in ipairs(self._Listeners) do
            listener.Connected = false
        end
        table.clear(self._Listeners)
    end

    return signal
end

function Uranium:On(eventName, callback)
    assert(type(eventName) == "string" and eventName ~= "", "Event name must be a non-empty string")
    self._Signals[eventName] = self._Signals[eventName] or CreateSignal("Uranium." .. eventName)
    return self._Signals[eventName]:Connect(callback)
end

function Uranium:Emit(eventName, ...)
    local signal = self._Signals[eventName]
    if signal then
        signal:Fire(...)
    end
end

function Uranium:SafeCallback(label, callback, ...)
    if type(callback) ~= "function" then
        return false, "Callback is not a function"
    end

    local args = table.pack(...)
    local startedAt = os.clock()
    local result = table.pack(xpcall(function()
        return callback(table.unpack(args, 1, args.n))
    end, function(message)
        if debug and debug.traceback then
            return debug.traceback(tostring(message), 2)
        end
        return tostring(message)
    end))
    local elapsed = os.clock() - startedAt
    local metrics = self.Metrics
    if metrics then
        metrics.CallbackCalls += 1
        metrics.TotalCallbackTime += elapsed
        metrics.MaxCallbackTime = math.max(metrics.MaxCallbackTime, elapsed)
    end

    if not result[1] then
        if metrics then
            metrics.CallbackErrors += 1
            metrics.LastError = tostring(result[2])
        end
        local message = "[Uranium] " .. tostring(label or "Callback") .. " failed: " .. tostring(result[2])
        warn(message)
        if self.Debug and self._ScreenGui and self._ScreenGui.Parent then
            pcall(function()
                self:Notify({
                    Title = "Uranium Debug",
                    Content = tostring(label or "Callback") .. " failed. Check the console for details.",
                    Type = "Error",
                    Duration = 5,
                })
            end)
        end
        return false, result[2]
    end

    return true, table.unpack(result, 2, result.n)
end

local function CloneStateValue(value, depth)
    if type(value) ~= "table" then return value end
    depth = depth or 0
    if depth > 8 then return value end
    local copy = {}
    for key, child in pairs(value) do
        copy[key] = CloneStateValue(child, depth + 1)
    end
    return copy
end

local function ValuesEqual(a, b, depth)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    depth = depth or 0
    if depth > 8 then return false end

    for key, value in pairs(a) do
        if not ValuesEqual(value, b[key], depth + 1) then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

Uranium.StateManager = {
    Values = {},
    Controls = {},
}

function Uranium.StateManager:Register(flag, control)
    if type(flag) ~= "string" or flag == "" or type(control) ~= "table" then
        return false
    end
    self.Controls[flag] = control
    local value = control.GetValue and control:GetValue() or control.Value
    self.Values[flag] = CloneStateValue(value)
    return true
end

function Uranium.StateManager:Sync(flag, value, source)
    if type(flag) ~= "string" or flag == "" then return false end
    local previous = CloneStateValue(self.Values[flag])
    self.Values[flag] = CloneStateValue(value)
    if not ValuesEqual(previous, value) then
        Uranium:Emit("StateChanged", flag, value, previous, source)
    end
    return true
end

function Uranium.StateManager:Get(flag)
    local control = self.Controls[flag]
    if control then
        local ok, value = pcall(function()
            return control.GetValue and control:GetValue() or control.Value
        end)
        if ok then
            self.Values[flag] = value
        end
    end
    return CloneStateValue(self.Values[flag])
end

function Uranium.StateManager:Set(flag, value)
    local control = self.Controls[flag]
    if not control then return false, "Unknown flag: " .. tostring(flag) end

    if type(control.SetValue) == "function" then
        control:SetValue(value, true)
    elseif type(control.SetKey) == "function" then
        control:SetKey(value)
    else
        return false, "Control does not support programmatic value changes"
    end

    local current = control.GetValue and control:GetValue() or control.Value
    if current == nil then current = value end
    self:Sync(flag, current, control)
    return true
end

function Uranium.StateManager:Unregister(flag, control)
    if self.Controls[flag] and (control == nil or self.Controls[flag] == control) then
        self.Controls[flag] = nil
        self.Values[flag] = nil
        return true
    end
    return false
end

function Uranium.StateManager:GetAll()
    return CloneStateValue(self.Values)
end

local function DisposeResource(resource)
    if resource == nil then return end
    pcall(function()
        if typeof(resource) == "RBXScriptConnection" then
            resource:Disconnect()
        elseif typeof(resource) == "Instance" then
            resource:Destroy()
        elseif type(resource) == "function" then
            resource()
        elseif type(resource) == "table" then
            if type(resource.Disconnect) == "function" then
                resource:Disconnect()
            elseif type(resource.Destroy) == "function" then
                resource:Destroy()
            elseif type(resource.Cleanup) == "function" then
                resource:Cleanup()
            end
        end
    end)
end

local function CreateConnectionManager()
    local manager = { Items = {}, Destroyed = false }

    function manager:Add(resource)
        if resource == nil then return resource end
        if self.Destroyed then
            DisposeResource(resource)
            return resource
        end
        table.insert(self.Items, resource)
        return resource
    end

    function manager:Remove(resource, dispose)
        for index = #self.Items, 1, -1 do
            if self.Items[index] == resource then
                table.remove(self.Items, index)
                if dispose then DisposeResource(resource) end
                return true
            end
        end
        return false
    end

    function manager:Cleanup()
        for index = #self.Items, 1, -1 do
            DisposeResource(self.Items[index])
            self.Items[index] = nil
        end
    end

    function manager:Destroy()
        if self.Destroyed then return end
        self:Cleanup()
        self.Destroyed = true
    end

    return manager
end

function Uranium:CreateConnectionManager()
    return CreateConnectionManager()
end


-- ============================================================================
-- SCRIPT TOOLKIT: COMPONENT REGISTRY, PLUGINS, VALIDATION, LOCALIZATION
-- ============================================================================
Uranium.ComponentRegistry = {}
Uranium.Plugins = {}
Uranium.Locales = { en = {} }
Uranium.Locale = "en"
Uranium._NotificationHistory = {}
Uranium._ActiveNotifications = {}
Uranium._NextNotificationId = 0

function Uranium:RegisterComponent(name, factory)
    assert(type(name) == "string" and name ~= "", "Component name must be a non-empty string")
    assert(type(factory) == "function", "Component factory must be a function")
    if self.ComponentRegistry[name] then return false, "Component already registered: " .. name end
    self.ComponentRegistry[name] = factory
    self:Emit("ComponentTypeRegistered", name)
    return true
end

function Uranium:UnregisterComponent(name)
    if not self.ComponentRegistry[name] then return false end
    self.ComponentRegistry[name] = nil
    self:Emit("ComponentTypeUnregistered", name)
    return true
end

function Uranium:RegisterLocale(locale, translations)
    assert(type(locale) == "string" and locale ~= "", "Locale must be a non-empty string")
    assert(type(translations) == "table", "Translations must be a table")
    self.Locales[locale] = table.clone(translations)
    self:Emit("LocaleRegistered", locale)
    return true
end

function Uranium:SetLocale(locale)
    if not self.Locales[locale] then return false, "Unknown locale: " .. tostring(locale) end
    if self.Locale == locale then return true end
    local previous = self.Locale
    self.Locale = locale
    self:Emit("LocaleChanged", locale, previous)
    return true
end

function Uranium:T(key, fallback)
    local current = self.Locales[self.Locale] or {}
    local english = self.Locales.en or {}
    return current[key] or english[key] or fallback or key
end

function Uranium:Localize(instance, property, key, fallback)
    if not instance or type(property) ~= "string" then return nil end
    local function apply()
        if instance.Parent == nil then return end
        pcall(function() instance[property] = self:T(key, fallback) end)
    end
    apply()
    return self:On("LocaleChanged", apply)
end

Uranium.Validation = {}

function Uranium.Validation.Required(value)
    if value == nil or value == "" then return false, "This field is required" end
    return true
end

function Uranium.Validation.Number(value, minimum, maximum)
    local number = tonumber(value)
    if not number then return false, "Enter a valid number" end
    if minimum ~= nil and number < minimum then return false, "Value must be at least " .. tostring(minimum) end
    if maximum ~= nil and number > maximum then return false, "Value must be at most " .. tostring(maximum) end
    return true, number
end

function Uranium.Validation.Length(value, minimum, maximum)
    local length = #tostring(value or "")
    if minimum ~= nil and length < minimum then return false, "Minimum length is " .. tostring(minimum) end
    if maximum ~= nil and length > maximum then return false, "Maximum length is " .. tostring(maximum) end
    return true
end

function Uranium.Validation.OneOf(value, allowed)
    for _, candidate in ipairs(allowed or {}) do
        if candidate == value then return true end
    end
    return false, "Value is not one of the allowed options"
end

function Uranium.Validation.Validate(value, rules)
    rules = rules or {}
    if rules.Required then
        local ok, message = Uranium.Validation.Required(value)
        if not ok then return false, message end
    end
    if rules.Numeric or rules.Min ~= nil or rules.Max ~= nil then
        local ok, result = Uranium.Validation.Number(value, rules.Min, rules.Max)
        if not ok then return false, result end
    end
    if rules.MinLength ~= nil or rules.MaxLength ~= nil then
        local ok, message = Uranium.Validation.Length(value, rules.MinLength, rules.MaxLength)
        if not ok then return false, message end
    end
    if rules.Pattern and not string.match(tostring(value or ""), rules.Pattern) then
        return false, rules.PatternMessage or "Value has an invalid format"
    end
    if rules.Allowed then
        local ok, message = Uranium.Validation.OneOf(value, rules.Allowed)
        if not ok then return false, message end
    end
    if type(rules.Custom) == "function" then
        local ok, valid, message = pcall(rules.Custom, value)
        if not ok then return false, "Validator error: " .. tostring(valid) end
        if valid == false then return false, message or "Value is invalid" end
    end
    return true, value
end

function Uranium:RegisterPlugin(name, plugin)
    assert(type(name) == "string" and name ~= "", "Plugin name must be a non-empty string")
    assert(type(plugin) == "table", "Plugin must be a local table/module")
    if self.Plugins[name] then return false, "Plugin already registered: " .. name end
    if type(plugin.Init) ~= "function" then return false, "Plugin must expose Init(library, context)" end

    local registeredComponents, connections = {}, {}
    local context = {
        RegisterComponent = function(componentName, factory)
            local ok, message = self:RegisterComponent(componentName, factory)
            if ok then table.insert(registeredComponents, componentName) end
            return ok, message
        end,
        UnregisterComponent = function(componentName)
            for index = #registeredComponents, 1, -1 do
                if registeredComponents[index] == componentName then table.remove(registeredComponents, index) end
            end
            return self:UnregisterComponent(componentName)
        end,
        On = function(eventName, callback)
            local connection = self:On(eventName, callback)
            if connection then table.insert(connections, connection) end
            return connection
        end,
        Emit = function(eventName, ...)
            return self:Emit(eventName, ...)
        end,
        Notify = function(config)
            return self:Notify(config)
        end,
    }
    local ok, cleanupOrError = self:SafeCallback("Plugin.Init:" .. name, plugin.Init, self, context)
    if not ok then
        for _, connection in ipairs(connections) do pcall(function() connection:Disconnect() end) end
        for _, componentName in ipairs(registeredComponents) do self:UnregisterComponent(componentName) end
        return false, cleanupOrError
    end
    self.Plugins[name] = {
        Name = name,
        Module = plugin,
        Cleanup = type(cleanupOrError) == "function" and cleanupOrError or nil,
        Connections = connections,
        Components = registeredComponents,
        LoadedAt = os.time(),
    }
    self:Emit("PluginLoaded", name)
    return true
end

function Uranium:UnregisterPlugin(name)
    local record = self.Plugins[name]
    if not record then return false end
    if record.Cleanup then pcall(record.Cleanup) end
    for _, connection in ipairs(record.Connections or {}) do
        pcall(function() connection:Disconnect() end)
    end
    for _, componentName in ipairs(record.Components or {}) do
        self:UnregisterComponent(componentName)
    end
    if type(record.Module.Unload) == "function" then
        self:SafeCallback("Plugin.Unload:" .. name, record.Module.Unload, self)
    end
    self.Plugins[name] = nil
    self:Emit("PluginUnloaded", name)
    return true
end

function Uranium:UnloadAllPlugins()
    local names = {}
    for name in pairs(self.Plugins) do table.insert(names, name) end
    for _, name in ipairs(names) do self:UnregisterPlugin(name) end
    return #names
end

function Uranium:GetPerformanceStats()
    local metrics = self.Metrics or {}
    local calls = tonumber(metrics.CallbackCalls) or 0
    local total = tonumber(metrics.TotalCallbackTime) or 0
    return {
        CallbackCalls = calls,
        CallbackErrors = tonumber(metrics.CallbackErrors) or 0,
        TotalCallbackTime = total,
        AverageCallbackTime = calls > 0 and total / calls or 0,
        MaxCallbackTime = tonumber(metrics.MaxCallbackTime) or 0,
        LastError = metrics.LastError,
    }
end

function Uranium:GetDiagnostics(window)
    local components, connections, tabs, sections = 0, 0, 0, 0
    if window then
        tabs = #window._Tabs
        for _, tab in ipairs(window._Tabs) do
            for _, section in ipairs(tab._Sections) do
                sections += 1
                for _, item in ipairs(section._Items) do
                    if item.Component and not item.Component._Destroyed then components += 1 end
                end
            end
        end
        connections = window._ConnectionManager and #window._ConnectionManager.Items or 0
    end
    local signalListeners = 0
    for _, signal in pairs(self._Signals) do
        signalListeners += #(signal._Listeners or {})
    end
    return {
        Version = self.Version,
        Flags = (function() local n=0 for _ in pairs(self.Flags) do n+=1 end return n end)(),
        Components = components,
        Tabs = tabs,
        Sections = sections,
        Connections = connections,
        SignalListeners = signalListeners,
        ThemeBindings = #self._ThemeBindings,
        RegisteredComponentTypes = (function() local n=0 for _ in pairs(self.ComponentRegistry) do n+=1 end return n end)(),
        LoadedPlugins = (function() local n=0 for _ in pairs(self.Plugins) do n+=1 end return n end)(),
        Performance = self:GetPerformanceStats(),
        Commands = window and #(window._Commands or {}) or 0,
    }
end

-- ============================================================================
-- LIVE THEME ENGINE
-- ============================================================================
local function DarkenColor(c, factor)
    return Color3.new(
        math.clamp(c.R * factor, 0, 1),
        math.clamp(c.G * factor, 0, 1),
        math.clamp(c.B * factor, 0, 1)
    )
end

local function BlendColor(a, b, alpha)
    return a:Lerp(b, math.clamp(alpha, 0, 1))
end

function Uranium:_BindTheme(obj, prop, key)
    table.insert(self._ThemeBindings, { Obj = obj, Prop = prop, Key = key })
end

function Uranium:_BindThemeCallback(obj, fn)
    table.insert(self._ThemeBindings, { Obj = obj, Fn = fn })
end

function Uranium:UpdateTheme()
    local accent = self.Theme.Accent
    self.Theme.AccentGlow = BlendColor(accent, Color3.fromRGB(0, 0, 0), 0.12)
    self.Theme.AccentDark = BlendColor(accent, self.Theme.CardBg, 0.72)

    local alive = {}
    for _, b in ipairs(self._ThemeBindings) do
        if b.Obj and b.Obj.Parent ~= nil then
            table.insert(alive, b)
            if b.Fn then
                pcall(b.Fn, self.Theme)
            elseif b.Prop and b.Key and self.Theme[b.Key] then
                pcall(function()
                    b.Obj[b.Prop] = self.Theme[b.Key]
                end)
            end
        end
    end
    self._ThemeBindings = alive

    local gui = self._ScreenGui
    if gui and gui.Parent then
        local textSizes = self.Theme.TextSizes or {}
        local cornerRadii = self.Theme.CornerRadii or {}
        local transparency = self.Theme.Transparency or {}
        local custom = self.Theme.Custom or {}
        for _, node in ipairs(gui:GetDescendants()) do
            if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
                if type(textSizes.Default) == "number" then node.TextSize = textSizes.Default end
                pcall(function()
                    local weight = node.FontFace.Weight
                    if weight == Enum.FontWeight.Bold then node.FontFace = self.Fonts.Bold
                    elseif weight == Enum.FontWeight.Medium then node.FontFace = self.Fonts.Medium
                    else node.FontFace = self.Fonts.Regular end
                end)
            elseif node:IsA("UICorner") and type(cornerRadii.Default) == "number" then
                node.CornerRadius = UDim.new(0, cornerRadii.Default)
            elseif node.Name == "DropShadow" and node:IsA("ImageLabel") then
                if type(custom.ShadowImage) == "string" then node.Image = custom.ShadowImage end
                if type(custom.ShadowTransparency) == "number" then node.ImageTransparency = math.clamp(custom.ShadowTransparency, 0, 1) end
            end
            if node:IsA("GuiObject") and type(transparency.Background) == "number" then
                local baseTransparency = node:GetAttribute("UraniumBaseBackgroundTransparency")
                if type(baseTransparency) ~= "number" then
                    baseTransparency = node.BackgroundTransparency
                    node:SetAttribute("UraniumBaseBackgroundTransparency", baseTransparency)
                end
                local extraTransparency = math.clamp(transparency.Background, 0, 1)
                node.BackgroundTransparency = baseTransparency + ((1 - baseTransparency) * extraTransparency)
            end
            if (node:IsA("ImageLabel") or node:IsA("ImageButton")) and type(transparency.Image) == "number" then
                local baseImageTransparency = node:GetAttribute("UraniumBaseImageTransparency")
                if type(baseImageTransparency) ~= "number" then
                    baseImageTransparency = node.ImageTransparency
                    node:SetAttribute("UraniumBaseImageTransparency", baseImageTransparency)
                end
                local extraImageTransparency = math.clamp(transparency.Image, 0, 1)
                node.ImageTransparency = baseImageTransparency + ((1 - baseImageTransparency) * extraImageTransparency)
            end
        end
    end

    self:Emit("ThemeChanged", self.Theme)
end

function Uranium:OnThemeChanged(callback)
    return self:On("ThemeChanged", callback)
end

function Uranium:ApplyTheme(newTheme)
    if type(newTheme) ~= "table" then return end
    self.Theme.Custom = self.Theme.Custom or {}
    self.Theme.TextSizes = self.Theme.TextSizes or {}
    self.Theme.CornerRadii = self.Theme.CornerRadii or {}
    self.Theme.Transparency = self.Theme.Transparency or {}
    self.Theme.Animations = self.Theme.Animations or {}
    for k, v in pairs(newTheme) do
        if typeof(v) == "Color3" and self.Theme[k] ~= nil then
            self.Theme[k] = v
        elseif k == "TextSizes" or k == "CornerRadii" or k == "Transparency" or k == "Animations" or k == "Custom" then
            if type(v) == "table" then
                for subKey, subValue in pairs(v) do self.Theme[k][subKey] = subValue end
            end
        elseif k == "Font" or k == "FontRegular" or k == "FontMedium" or k == "FontBold" then
            self.Theme.Custom[k] = v
        end
    end
    if newTheme.CardBg and not newTheme.CardHover then
        self.Theme.CardHover = BlendColor(newTheme.CardBg, Color3.fromRGB(255, 255, 255), 0.04)
    end
    if newTheme.ElementBg and not newTheme.ElementHover then
        self.Theme.ElementHover = BlendColor(newTheme.ElementBg, Color3.fromRGB(255, 255, 255), 0.05)
    end
    if newTheme.CardStroke and not newTheme.WindowStroke then
        self.Theme.WindowStroke = newTheme.CardStroke
    end
    if newTheme.CardStroke and not newTheme.SidebarStroke then
        self.Theme.SidebarStroke = newTheme.CardStroke
    end
    if newTheme.CardStroke and not newTheme.ElementStroke then
        self.Theme.ElementStroke = BlendColor(newTheme.CardStroke, Color3.fromRGB(255, 255, 255), 0.06)
    end
    if newTheme.CardBg and not newTheme.InputBg then
        self.Theme.InputBg = DarkenColor(newTheme.CardBg, 0.78)
    end

    local function resolveFont(value)
        if typeof(value) == "Font" then return value end
        if typeof(value) == "EnumItem" and value.EnumType == Enum.Font then
            return Font.fromEnum(value)
        end
        if type(value) == "string" and value ~= "" then
            local enumName = value:gsub("^Enum%.Font%.", "")
            local enumFont = Enum.Font[enumName]
            if enumFont then
                local ok, font = pcall(function() return Font.fromEnum(enumFont) end)
                if ok then return font end
            end
            local ok, font = pcall(function() return Font.new(value) end)
            if ok then return font end
        end
        return nil
    end
    local regular = resolveFont(newTheme.FontRegular or (newTheme.Custom and newTheme.Custom.FontRegular))
    local medium = resolveFont(newTheme.FontMedium or (newTheme.Custom and newTheme.Custom.FontMedium))
    local bold = resolveFont(newTheme.FontBold or (newTheme.Custom and newTheme.Custom.FontBold))
    local all = resolveFont(newTheme.Font or (newTheme.Custom and newTheme.Custom.Font))
    if regular then self.Fonts.Regular = regular end
    if medium then self.Fonts.Medium = medium end
    if bold then self.Fonts.Bold = bold end
    if all then self.Fonts.Regular, self.Fonts.Medium, self.Fonts.Bold = all, all, all end

    self:UpdateTheme()
end

function Uranium:CreateTheme(overrides)
    local theme = table.clone(self.Theme)
    for _, key in ipairs({ "Custom", "TextSizes", "CornerRadii", "Transparency", "Animations" }) do
        theme[key] = table.clone(self.Theme[key] or {})
    end
    for key, value in pairs(overrides or {}) do
        if type(value) == "table" and type(theme[key]) == "table" then
            for subKey, subValue in pairs(value) do theme[key][subKey] = subValue end
        else
            theme[key] = value
        end
    end
    return theme
end

-- ============================================================================
-- LUCIDE ICONS LOADER
-- ============================================================================
local LucideDirect = nil
local DirectAttempted = false
local FallbackRegistry = {}
local FallbackAttempted = false

local IconAliases = {
    ["radiation"]      = { "atom", "zap", "flame" },
    ["panel-left"]     = { "sidebar", "columns", "menu" },
    ["bar-chart-2"]    = { "bar-chart", "activity" },
    ["more-vertical"]  = { "more-horizontal", "ellipsis-vertical" },
    ["trash-2"]        = { "trash", "x" },
    ["refresh-cw"]     = { "rotate-cw", "refresh-ccw" },
    ["alert-triangle"] = { "triangle-alert", "alert-circle" },
    ["check-circle"]   = { "circle-check", "check" },
    ["x-circle"]       = { "circle-x", "x" },
    ["eye-off"]        = { "eye", "shield-off" },
    ["gamepad-2"]      = { "gamepad", "monitor" },
    ["palette"]        = { "paintbrush", "sparkles" },
    ["save"]           = { "hard-drive", "folder" },
    ["hard-drive"]     = { "database", "cpu" },
    ["code"]           = { "terminal", "file-code" },
    ["folder-open"]    = { "folder", "file" },
}

local function HttpFetchLua(url)
    local ok, result = pcall(function()
        local body = game:HttpGet(url)
        local fn = loadstring(body)
        return fn and fn()
    end)
    if ok and result then
        return result
    end
    return nil
end

local function EnsureLucideDirect()
    if DirectAttempted then return end
    DirectAttempted = true

    -- Pin the icon provider to a verified commit so upstream main changes cannot
    -- silently alter the loader between Uranium releases.
    local urls = {
        "https://raw.githubusercontent.com/notpoiu/lucide-roblox-direct/04f2bbae632268b1c165b4e477340b1566606958/source.lua",
    }
    for _, url in ipairs(urls) do
        local mod = HttpFetchLua(url)
        if type(mod) == "table" and type(mod.GetAsset) == "function" then
            LucideDirect = mod
            break
        end
    end
end

local function RegisterIconMap(map)
    if type(map) ~= "table" then return end
    for k, v in pairs(map) do
        if type(k) == "string" and (type(v) == "string" or type(v) == "table") then
            local lower = string.lower(k)
            FallbackRegistry[lower] = v
            local stripped = lower:gsub("^lucide[%-%_:]", "")
            FallbackRegistry[stripped] = v
            FallbackRegistry[stripped:gsub("_", "-")] = v
        end
    end
end

local function EnsureFallbackIcons()
    if FallbackAttempted then return end
    FallbackAttempted = true

    -- Fallback is pinned as well; icons remain available if LucideDirect fails.
    local sources = {
        "https://raw.githubusercontent.com/dawid-scripts/Fluent/78ba067d6f927fe45557c79da05853331b89480e/src/Icons.lua",
        
    }

    for _, url in ipairs(sources) do
        local res = HttpFetchLua(url)
        if type(res) == "table" then
            if type(res.Assets) == "table" then
                RegisterIconMap(res.Assets)
            elseif type(res.assets) == "table" then
                RegisterIconMap(res.assets)
            elseif type(res.Icons) == "table" then
                RegisterIconMap(res.Icons)
            elseif type(res.icons) == "table" then
                RegisterIconMap(res.icons)
            else
                RegisterIconMap(res)
            end
            if next(FallbackRegistry) ~= nil then
                break
            end
        end
    end
end

local function NormalizeIconName(name)
    if type(name) == "number" then
        return "rbxassetid://" .. tostring(name), true
    end
    if type(name) ~= "string" then return nil, false end
    local trimmed = name:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" then return nil, false end
    if trimmed:match("^%d+$") then
        return "rbxassetid://" .. trimmed, true
    end
    if trimmed:find("^rbxassetid://") or trimmed:find("^rbxthumb://") or trimmed:find("^http") then
        return trimmed, true
    end
    local lower = string.lower(trimmed):gsub("^lucide[%-%_:]", "")
    return lower, false
end

local function LookupSingleIcon(key)
    EnsureLucideDirect()
    if LucideDirect then
        local ok, asset = pcall(LucideDirect.GetAsset, key)
        if not ok then
            ok, asset = pcall(LucideDirect.GetAsset, LucideDirect, key)
        end
        if ok and asset then
            return asset
        end
    end

    EnsureFallbackIcons()
    return FallbackRegistry[key]
        or FallbackRegistry[key:gsub("_", "-")]
        or FallbackRegistry["lucide-" .. key]
end

function Uranium:GetIcon(name)
    local key, isRawUrl = NormalizeIconName(name)
    if not key then return nil end
    if isRawUrl then return key end

    local found = LookupSingleIcon(key)
    if found then return found end

    local aliases = IconAliases[key]
    if aliases then
        for _, alt in ipairs(aliases) do
            local altFound = LookupSingleIcon(alt)
            if altFound then return altFound end
        end
    end
    return nil
end

local function ToVector2(val)
    if typeof(val) == "Vector2" then
        return val
    elseif type(val) == "table" and val[1] and val[2] then
        return Vector2.new(val[1], val[2])
    end
    return Vector2.new(0, 0)
end

local function ApplyIcon(imageLabel, iconName, color)
    imageLabel.ScaleType = Enum.ScaleType.Fit
    if color then
        imageLabel.ImageColor3 = color
    end

    local data = Uranium:GetIcon(iconName)
    if type(data) == "string" then
        imageLabel.Image = data
        imageLabel.ImageRectOffset = Vector2.new(0, 0)
        imageLabel.ImageRectSize = Vector2.new(0, 0)
        imageLabel.Visible = true
        return true
    elseif type(data) == "table" then
        local img = data.Url or data.url or data.Image or data.image or data.Id or data.id or data[1]
        if type(img) == "number" then
            img = "rbxassetid://" .. tostring(img)
        end
        if type(img) == "string" and img ~= "" then
            imageLabel.Image = img
            imageLabel.ImageRectOffset = ToVector2(data.ImageRectOffset or data.rectOffset)
            imageLabel.ImageRectSize = ToVector2(data.ImageRectSize or data.rectSize)
            imageLabel.Visible = true
            return true
        end
    end

    imageLabel.Image = ""
    imageLabel.Visible = false
    return false
end

-- ============================================================================
-- UTILITIES & ANIMATION HELPERS
-- ============================================================================
local function Create(className, props, children)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            if k == "TextSize" and type(v) == "number" and Uranium.Theme.TextSizes and Uranium.Theme.TextSizes.Default then
                inst[k] = Uranium.Theme.TextSizes.Default
            else
                inst[k] = v
            end
        end
    end
    if children then
        for _, child in ipairs(children) do
            child.Parent = inst
        end
    end
    return inst
end

local ActiveTweens = setmetatable({}, { __mode = "k" })

local function GetTweenChannel(props, explicit)
    if explicit then return explicit end
    local firstKey = next(props)
    if not firstKey then return "_default" end
    if next(props, firstKey) == nil then
        return firstKey
    end
    local keys = {}
    for k in pairs(props) do
        table.insert(keys, k)
    end
    table.sort(keys)
    return table.concat(keys, "|")
end

local function Tween(inst, duration, props, style, direction, channel)
    if not inst or not inst.Parent then return nil end
    local animationConfig = Uranium.Theme.Animations or {}
    if animationConfig.Enabled == false then
        for property, value in pairs(props) do inst[property] = value end
        return nil
    end
    if type(animationConfig.Speed) == "number" and animationConfig.Speed > 0 then
        duration = (duration or 0.18) / animationConfig.Speed
    end
    local bucket = ActiveTweens[inst]
    if not bucket then
        bucket = {}
        ActiveTweens[inst] = bucket
    end

    local key = GetTweenChannel(props, channel)
    if bucket[key] then
        pcall(function() bucket[key]:Cancel() end)
    end

    local info = TweenInfo.new(
        duration or 0.18,
        style or Enum.EasingStyle.Quint,
        direction or Enum.EasingDirection.Out
    )
    local t = TweenService:Create(inst, info, props)
    bucket[key] = t
    t.Completed:Connect(function()
        if bucket[key] == t then
            bucket[key] = nil
        end
    end)
    t:Play()
    return t
end

local function CancelTweensUnder(root)
    if not root then return end
    for instance, bucket in pairs(ActiveTweens) do
        local belongs = instance == root
        if not belongs then
            local ok, result = pcall(function() return instance:IsDescendantOf(root) end)
            belongs = ok and result
        end
        if belongs then
            for key, tween in pairs(bucket) do
                pcall(function() tween:Cancel() end)
                bucket[key] = nil
            end
        end
    end
end

-- Usar solo para UDim2/números (nunca Color3 para evitar desbordes de color)
local function TweenSpring(inst, duration, props, channel)
    return Tween(inst, duration or 0.24, props, Enum.EasingStyle.Back, Enum.EasingDirection.Out, channel)
end

local function PulseClick(guiObj)
    if not guiObj or not guiObj.Parent then return end
    local sc = guiObj:FindFirstChildOfClass("UIScale")
    if not sc then
        sc = Create("UIScale", { Scale = 1, Parent = guiObj })
    end
    Tween(sc, 0.06, { Scale = 0.96 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    task.delay(0.06, function()
        if sc and sc.Parent then
            TweenSpring(sc, 0.16, { Scale = 1 })
        end
    end)
end

local function GetContrastColor(bg)
    local lum = (0.299 * bg.R) + (0.587 * bg.G) + (0.114 * bg.B)
    return (lum > 0.56) and Color3.fromRGB(16, 20, 12) or Color3.fromRGB(244, 247, 244)
end

local function AddCorner(parent, radius)
    local configuredRadius = Uranium.Theme.CornerRadii and Uranium.Theme.CornerRadii.Default
    return Create("UICorner", {
        CornerRadius = UDim.new(0, configuredRadius or radius or 10),
        Parent = parent,
    })
end

local function AddStroke(parent, color, thickness, transparency)
    return Create("UIStroke", {
        Color = color or Uranium.Theme.CardStroke,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = parent,
    })
end

local function AddCardGlow(cardFrame, cardStroke, cornerRadius, initialEnabled)
    local radius = math.max((cornerRadius or 14) - 1, 4)
    local enabled = initialEnabled ~= false

    local glowLayer = Create("Frame", {
        Name = "GlowOverlay",
        BackgroundColor3 = Uranium.Theme.AccentGlow,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.new(1, -2, 1, -2),
        Position = UDim2.fromOffset(1, 1),
        Visible = enabled,
        ZIndex = 1,
        Parent = cardFrame,
    })
    AddCorner(glowLayer, radius)

    local glowGrad = Create("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Uranium.Theme.AccentGlow),
            ColorSequenceKeypoint.new(0.42, Uranium.Theme.AccentDark),
            ColorSequenceKeypoint.new(1, Uranium.Theme.CardBg),
        }),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.56),
            NumberSequenceKeypoint.new(0.36, 0.84),
            NumberSequenceKeypoint.new(0.75, 1),
            NumberSequenceKeypoint.new(1, 1),
        }),
        Parent = glowLayer,
    })

    local topHighlight = Create("Frame", {
        Name = "TopHighlight",
        BackgroundColor3 = Uranium.Theme.Accent,
        BorderSizePixel = 0,
        Size = UDim2.new(0.64, 0, 0, 2),
        Position = UDim2.new(0.18, 0, 0, 0),
        ZIndex = 2,
        Parent = glowLayer,
    }, {
        Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
        Create("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.5, 0.3),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }),
    })

    local strokeGrad
    if cardStroke then
        strokeGrad = Create("UIGradient", {
            Rotation = 90,
            Enabled = enabled,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, BlendColor(Uranium.Theme.Accent, Uranium.Theme.CardStroke, 0.35)),
                ColorSequenceKeypoint.new(0.45, Uranium.Theme.CardStroke),
                ColorSequenceKeypoint.new(1, Uranium.Theme.CardStroke),
            }),
            Parent = cardStroke,
        })
        cardStroke.Color = enabled and Color3.fromRGB(255, 255, 255) or Uranium.Theme.CardStroke
    end

    local function Sync(T)
        T = T or Uranium.Theme
        glowLayer.Visible = enabled
        glowLayer.BackgroundColor3 = T.AccentGlow
        glowGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, T.AccentGlow),
            ColorSequenceKeypoint.new(0.42, T.AccentDark),
            ColorSequenceKeypoint.new(1, T.CardBg),
        })
        topHighlight.BackgroundColor3 = T.Accent
        if cardStroke and strokeGrad then
            strokeGrad.Enabled = enabled
            strokeGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, BlendColor(T.Accent, T.CardStroke, 0.35)),
                ColorSequenceKeypoint.new(0.45, T.CardStroke),
                ColorSequenceKeypoint.new(1, T.CardStroke),
            })
            cardStroke.Color = enabled and Color3.fromRGB(255, 255, 255) or T.CardStroke
        end
    end

    Uranium:_BindThemeCallback(glowLayer, Sync)
    Sync(Uranium.Theme)

    return {
        SetEnabled = function(_, state)
            enabled = state == true
            Sync(Uranium.Theme)
        end,
        IsEnabled = function()
            return enabled
        end,
    }
end

local function GetSafeGuiParent()
    if gethui then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local ok, cg = pcall(function() return CoreGui end)
    if ok and cg then
        local test = pcall(function()
            local f = Instance.new("Folder")
            f.Parent = cg
            f:Destroy()
        end)
        if test then return cg end
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local function RoundNumber(num, decimals)
    local mult = 10 ^ (decimals or 0)
    return math.floor(num * mult + 0.5) / mult
end

local function FormatKeyName(key)
    if not key then return "None" end
    if typeof(key) == "EnumItem" then
        local n = key.Name
        local map = {
            RightControl = "RCtrl",
            LeftControl  = "LCtrl",
            RightShift   = "RShift",
            LeftShift    = "LShift",
            RightAlt     = "RAlt",
            LeftAlt      = "LAlt",
            MouseButton1 = "MB1",
            MouseButton2 = "MB2",
            MouseButton3 = "MB3",
        }
        return map[n] or n
    end
    return tostring(key)
end

local function ColorToHex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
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

-- ============================================================================
-- NOTIFICATIONS SYSTEM
-- ============================================================================
local NotifyHolder = nil

local function EnsureNotifyHolder(screenGui)
    if NotifyHolder and NotifyHolder.Parent then return NotifyHolder end
    NotifyHolder = Create("Frame", {
        Name = "Notifications",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -336, 1, -24),
        AnchorPoint = Vector2.new(0, 1),
        Size = UDim2.new(0, 316, 0, 500),
        ZIndex = 100,
        Parent = screenGui,
    }, {
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Padding = UDim.new(0, 10),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    return NotifyHolder
end

function Uranium:Notify(config)
    config = config or {}
    if not self._ScreenGui or not self._ScreenGui.Parent then return end

    local holder = EnsureNotifyHolder(self._ScreenGui)
    local title = config.Title or "Uranium"
    local content = config.Content or ""
    local duration = math.max(0, tonumber(config.Duration) or 4)
    if config.Persistent then duration = 0 end
    local nType = config.Type or "Info"

    local defaultIcon = "sparkles"
    if nType == "Success" then
        defaultIcon = "check-circle"
    elseif nType == "Warning" then
        defaultIcon = "alert-triangle"
    elseif nType == "Error" then
        defaultIcon = "x-circle"
    end

    local function ResolveAccent(T)
        if config.Color and typeof(config.Color) == "Color3" then
            return config.Color
        elseif nType == "Warning" then
            return T.Warning
        elseif nType == "Error" then
            return T.Negative
        end
        return T.Accent
    end

    local accent = ResolveAccent(Uranium.Theme)

    local toast = Create("CanvasGroup", {
        Name = "Toast",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = true,
        GroupTransparency = 1,
        ZIndex = 101,
        Parent = holder,
    })
    AddCorner(toast, 12)

    -- The outline is a real descendant Frame, not a UIStroke or the
    -- CanvasGroup's own border. CanvasGroup therefore composites it with
    -- the rest of the toast during both the enter and exit fades.
    local toastBorder = Create("Frame", {
        Name = "ToastBorder",
        BackgroundColor3 = Uranium.Theme.CardStroke,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 101,
        Parent = toast,
    })
    AddCorner(toastBorder, 12)

    local toastSurface = Create("Frame", {
        Name = "ToastSurface",
        BackgroundColor3 = Uranium.Theme.CardBg,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(1, 1),
        Size = UDim2.new(1, -2, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 102,
        Parent = toastBorder,
    })
    AddCorner(toastSurface, 11)

    local accentBar = Create("Frame", {
        BackgroundColor3 = accent,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 1, -20),
        Position = UDim2.new(0, 0, 0, 10),
        ZIndex = 103,
        Parent = toastSurface,
    })
    AddCorner(accentBar, 2)

    local inner = Create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 103,
        Parent = toastSurface,
    }, {
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 12),
            PaddingBottom = UDim.new(0, 15),
            PaddingLeft = UDim.new(0, 16),
            PaddingRight = UDim.new(0, 14),
        }),
    })

    local iconBadge = Create("Frame", {
        BackgroundColor3 = Uranium.Theme.ElementBg,
        BackgroundTransparency = 0,
        BorderSizePixel = 1,
        BorderColor3 = Uranium.Theme.ElementStroke,
        Size = UDim2.fromOffset(30, 30),
        Position = UDim2.fromOffset(0, 1),
        ZIndex = 103,
        Parent = inner,
    })
    AddCorner(iconBadge, 8)

    local iconImg = Create("ImageLabel", {
        BackgroundTransparency = 1,
        ImageTransparency = 0,
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 104,
        Parent = iconBadge,
    })
    ApplyIcon(iconImg, config.Icon or defaultIcon, accent)

    local textStack = Create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(40, 0),
        Size = UDim2.new(1, -40, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 103,
        Parent = inner,
    }, {
        Create("UIListLayout", {
            Padding = UDim.new(0, 3),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local titleLbl = Create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 16),
        FontFace = Uranium.Fonts.Bold,
        Text = title,
        TextColor3 = Uranium.Theme.TextPrimary,
        TextTransparency = 0,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 103,
        Parent = textStack,
    })

    local contentLbl = Create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        FontFace = Uranium.Fonts.Regular,
        Text = content,
        TextColor3 = Uranium.Theme.TextSecondary,
        TextTransparency = 0,
        TextSize = 12,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Visible = content ~= "",
        ZIndex = 103,
        Parent = textStack,
    })

    local progressWrap = Create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 12, 1, -4),
        Size = UDim2.new(1, -24, 0, 2),
        ZIndex = 104,
        Parent = toastSurface,
    })

    local progress = Create("Frame", {
        BackgroundColor3 = accent,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 104,
        Parent = progressWrap,
    })
    AddCorner(progress, 2)

    self._NextNotificationId = (self._NextNotificationId or 0) + 1
    local record = {
        Id = tostring(os.time()) .. "_" .. tostring(self._NextNotificationId),
        Title = tostring(title),
        Content = tostring(content),
        Type = tostring(nType),
        Time = os.time(),
        Persistent = duration <= 0,
    }
    table.insert(self._NotificationHistory, record)
    while #self._NotificationHistory > 60 do table.remove(self._NotificationHistory, 1) end

    local handle = { Id = record.Id, Frame = toast, Record = record, Dismissed = false }
    self._ActiveNotifications[handle.Id] = handle
    local function dismiss()
        if handle.Dismissed then return end
        handle.Dismissed = true
        self._ActiveNotifications[handle.Id] = nil
        if not toast or not toast.Parent then return end
        local fadeOutDur = 0.2
        -- All notification visuals (including both borders) are native
        -- Frame rendering under this CanvasGroup. One tween fades them together.
        Tween(toast, fadeOutDur, { GroupTransparency = 1 })
        task.delay(fadeOutDur + 0.03, function()
            if toast and toast.Parent then toast:Destroy() end
        end)
    end
    function handle:Dismiss() dismiss() end
    function handle:Update(nextContent)
        if self.Dismissed then return false end
        contentLbl.Text = tostring(nextContent or "")
        contentLbl.Visible = contentLbl.Text ~= ""
        self.Record.Content = contentLbl.Text
        return true
    end
    function handle:SetProgress(value)
        if self.Dismissed then return false end
        local amount = math.clamp(tonumber(value) or 0, 0, 1)
        progress.Visible = true
        progress.Size = UDim2.new(amount, 0, 1, 0)
        progress.BackgroundTransparency = 0.25
        return true
    end

    local actions = config.Actions or {}
    if #actions > 0 then
        local actionHolder = Create("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 27),
            ZIndex = 104, Parent = textStack,
        }, {
            Create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
        })
        for index, action in ipairs(actions) do
            local actionButton = Create("TextButton", {
                BackgroundColor3 = action.Primary and Uranium.Theme.AccentDark or Uranium.Theme.InputBg,
                Size = UDim2.new(1 / #actions, -6, 1, 0),
                Text = tostring(action.Title or ("Action " .. index)),
                FontFace = Uranium.Fonts.Medium,
                TextColor3 = action.Primary and Uranium.Theme.Accent or Uranium.Theme.TextPrimary,
                TextSize = 10, LayoutOrder = index, ZIndex = 105, Parent = actionHolder,
            })
            AddCorner(actionButton, 6)
            Uranium:_BindThemeCallback(actionButton, function(T)
                actionButton.BackgroundColor3 = action.Primary and T.AccentDark or T.InputBg
                actionButton.TextColor3 = action.Primary and T.Accent or T.TextPrimary
            end)
            actionButton.MouseButton1Click:Connect(function()
                if action.Callback then Uranium:SafeCallback("NotificationAction:" .. tostring(action.Title), action.Callback, handle) end
                if action.DismissOnClick ~= false then handle:Dismiss() end
            end)
        end
    end

    -- Sincronización en vivo con ThemeManager
    Uranium:_BindThemeCallback(toast, function(T)
        local liveAccent = ResolveAccent(T)
        toastBorder.BackgroundColor3 = T.CardStroke
        toastSurface.BackgroundColor3 = T.CardBg
        accentBar.BackgroundColor3 = liveAccent
        iconBadge.BackgroundColor3 = T.ElementBg
        iconBadge.BorderColor3 = T.ElementStroke
        iconImg.ImageColor3 = liveAccent
        titleLbl.TextColor3 = T.TextPrimary
        contentLbl.TextColor3 = T.TextSecondary
        progress.BackgroundColor3 = liveAccent
    end)

    -- The complete toast enters as one composited layer, matching dismissal.
    local fadeInDur = 0.2
    Tween(toast, fadeInDur, { GroupTransparency = 0 })
    if duration > 0 then
        Tween(progress, duration, { Size = UDim2.new(0, 0, 1, 0) }, Enum.EasingStyle.Linear)
        task.delay(duration, function()
            if not handle.Dismissed then handle:Dismiss() end
        end)
    else
        progress.Visible = false
    end
    return handle
end

function Uranium:GetNotificationHistory()
    local snapshot = {}
    for index, record in ipairs(self._NotificationHistory) do
        snapshot[index] = table.clone(record)
    end
    return snapshot
end

function Uranium:ClearNotificationHistory()
    table.clear(self._NotificationHistory)
end

function Uranium:DismissAllNotifications()
    local pending = {}
    for _, handle in pairs(self._ActiveNotifications) do table.insert(pending, handle) end
    for _, handle in ipairs(pending) do handle:Dismiss() end
    return #pending
end

-- ============================================================================
-- CREATE WINDOW
-- ============================================================================
function Uranium:CreateWindow(config)
    config = config or {}
    EnsureLucideDirect()

    if config.Accent and typeof(config.Accent) == "Color3" then
        Uranium:ApplyTheme({ Accent = config.Accent })
    end

    local windowTitle = config.Title or "Uranium"
    local toggleKey = config.ToggleKey or Enum.KeyCode.RightControl
    local defaultSize = config.Size or UDim2.fromOffset(900, 565)
    local defaultPosition = config.Position or UDim2.fromScale(0.5, 0.5)
    local logoAsset = config.Logo or config.Icon
    local unlockMouse = config.UnlockMouse ~= false
    Uranium.Debug = config.Debug == true
    local responsiveMinScale = math.clamp(tonumber(config.ResponsiveMinScale) or 0.48, 0.25, 1)
    local responsiveMaxScale = math.clamp(tonumber(config.ResponsiveMaxScale) or 1, responsiveMinScale, 1)
    local compactBreakpoint = math.max(360, tonumber(config.CompactBreakpoint) or 740)
    local autoResponsive = config.Responsive ~= false
    local sidebarExpandedW = 216
    local sidebarCollapsedW = 64
    local sidebarCollapsed = false
    local SetSidebarCollapsed
    local isVisible = true
    local responsiveScale = 1
    local isCompactMode = false
    local CloseStatMenu
    local ClampMainFrameToViewport

    local Connections = {}
    local ConnectionManager = CreateConnectionManager()
    local function Track(conn)
        table.insert(Connections, conn)
        ConnectionManager:Add(conn)
        return conn
    end

    local ScreenGui = Create("ScreenGui", {
        Name = "UraniumUI_" .. tostring(math.random(1000, 9999)),
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        DisplayOrder = config.AlwaysOnTop == true and 10000 or 100,
        Parent = GetSafeGuiParent(),
    })
    Uranium._ScreenGui = ScreenGui

    local MainFrame = Create("Frame", {
        Name = "MainFrame",
        BackgroundTransparency = 1,
        Position = defaultPosition,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = defaultSize,
        ClipsDescendants = false,
        ZIndex = 2,
        Parent = ScreenGui,
    })

    Create("ImageLabel", {
        Name = "DropShadow",
        BackgroundTransparency = 1,
        Image = "rbxassetid://6015897843",
        ImageColor3 = Color3.fromRGB(0, 0, 0),
        ImageTransparency = 0.55,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Size = UDim2.new(1, 38, 1, 38),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 1,
        Parent = MainFrame,
    })

    local WindowSurface = Create("TextButton", {
        Name = "WindowSurface",
        BackgroundColor3 = Uranium.Theme.WindowBg,
        Size = UDim2.fromScale(1, 1),
        Text = "",
        AutoButtonColor = false,
        Active = true,
        Modal = unlockMouse,
        Selectable = false,
        ClipsDescendants = false,
        ZIndex = 2,
        Parent = MainFrame,
    })
    AddCorner(WindowSurface, 16)
    local WindowStroke = AddStroke(WindowSurface, Uranium.Theme.WindowStroke, 1)
    Uranium:_BindTheme(WindowSurface, "BackgroundColor3", "WindowBg")
    Uranium:_BindTheme(WindowStroke, "Color", "WindowStroke")

    local UIScale = Create("UIScale", {
        Scale = 0.94,
        Parent = MainFrame,
    })

    -- ========================================================================
    -- CURSOR LOCK / UNLOCK MANAGER (On-Demand RenderStepped)
    -- ========================================================================
    local isRotatingCamera = false
    local cursorStepConn = nil

    local function IsMouseOverUranium(pos)
        if not ScreenGui or not ScreenGui.Parent then return false end
        for _, child in ipairs(ScreenGui:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible and child.Name ~= "Notifications" then
                local p, s = child.AbsolutePosition, child.AbsoluteSize
                if pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y then
                    return true
                end
            end
        end
        return false
    end

    local function StopCursorLoop()
        if cursorStepConn then
            cursorStepConn:Disconnect()
            cursorStepConn = nil
        end
    end

    local function StartCursorLoop()
        if cursorStepConn or not unlockMouse then return end
        cursorStepConn = RunService.RenderStepped:Connect(function()
            if not isVisible or not MainFrame or not MainFrame.Visible then
                StopCursorLoop()
                return
            end

            if isRotatingCamera then
                if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                    isRotatingCamera = false
                else
                    if WindowSurface.Modal then WindowSurface.Modal = false end
                    return
                end
            end

            if not WindowSurface.Modal then WindowSurface.Modal = true end
            if not UserInputService.MouseIconEnabled then UserInputService.MouseIconEnabled = true end
            if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            end
        end)
    end

    local function ApplyCursorState(open)
        if not unlockMouse then return end
        isRotatingCamera = false
        if open then
            WindowSurface.Modal = true
            UserInputService.MouseIconEnabled = true
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            StartCursorLoop()
        else
            StopCursorLoop()
            WindowSurface.Modal = false
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled = true
        end
    end

    if unlockMouse then
        ApplyCursorState(true)

        Track(UserInputService.InputBegan:Connect(function(inp, gameProcessed)
            if not isVisible or not MainFrame or not MainFrame.Visible then return end
            if inp.UserInputType == Enum.UserInputType.MouseButton2
                and not gameProcessed
                and not IsMouseOverUranium(inp.Position)
            then
                isRotatingCamera = true
                WindowSurface.Modal = false
            end
        end))

        Track(UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton2 and isRotatingCamera then
                isRotatingCamera = false
                if isVisible and MainFrame and MainFrame.Visible then
                    WindowSurface.Modal = true
                    UserInputService.MouseIconEnabled = true
                    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                end
            end
        end))
    end

    -- ========================================================================
    -- FIXED LEFT SIDEBAR (Floating Inset Panel - Draggable Only)
    -- ========================================================================
    local Sidebar = Create("TextButton", {
        Name = "Sidebar",
        BackgroundColor3 = Uranium.Theme.SidebarBg,
        Position = UDim2.fromOffset(10, 10),
        Size = UDim2.new(0, sidebarExpandedW, 1, -20),
        Text = "",
        AutoButtonColor = false,
        Active = true,
        Selectable = false,
        ClipsDescendants = true,
        ZIndex = 5,
        Parent = WindowSurface,
    })
    AddCorner(Sidebar, 13)
    local SidebarStroke = AddStroke(Sidebar, Uranium.Theme.SidebarStroke, 1)
    Uranium:_BindTheme(Sidebar, "BackgroundColor3", "SidebarBg")
    Uranium:_BindTheme(SidebarStroke, "Color", "SidebarStroke")

    local BrandHeader = Create("Frame", {
        Name = "BrandHeader",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 56),
        ZIndex = 6,
        Parent = Sidebar,
    })

    local BrandBadge
    local parsedLogo, isRawLogo = NormalizeIconName(logoAsset)

    if isRawLogo and parsedLogo then
        BrandBadge = Create("ImageLabel", {
            Name = "BrandLogo",
            BackgroundColor3 = Uranium.Theme.ElementBg,
            BackgroundTransparency = config.LogoBackground == false and 1 or 0.4,
            Position = UDim2.fromOffset(14, 13),
            Size = UDim2.fromOffset(30, 30),
            Image = parsedLogo,
            ImageColor3 = Color3.fromRGB(255, 255, 255),
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = 7,
            Parent = BrandHeader,
        })
        AddCorner(BrandBadge, config.LogoRound == false and 8 or 15)
        Uranium:_BindTheme(BrandBadge, "BackgroundColor3", "ElementBg")
    else
        BrandBadge = Create("Frame", {
            Name = "BrandBadge",
            BackgroundColor3 = Uranium.Theme.Accent,
            Position = UDim2.fromOffset(16, 15),
            Size = UDim2.fromOffset(26, 26),
            ZIndex = 7,
            Parent = BrandHeader,
        })
        Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = BrandBadge })
        local brandGrad = Create("UIGradient", {
            Rotation = 45,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, BlendColor(Uranium.Theme.Accent, Color3.fromRGB(255, 255, 255), 0.35)),
                ColorSequenceKeypoint.new(0.5, Uranium.Theme.Accent),
                ColorSequenceKeypoint.new(1, DarkenColor(Uranium.Theme.Accent, 0.55)),
            }),
            Parent = BrandBadge,
        })
        local BrandIcon = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(14, 14),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            ZIndex = 8,
            Parent = BrandBadge,
        })
        ApplyIcon(BrandIcon, config.LogoIcon or "radiation", GetContrastColor(Uranium.Theme.Accent))

        Uranium:_BindThemeCallback(BrandBadge, function(T)
            BrandBadge.BackgroundColor3 = T.Accent
            BrandIcon.ImageColor3 = GetContrastColor(T.Accent)
            brandGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, BlendColor(T.Accent, Color3.fromRGB(255, 255, 255), 0.35)),
                ColorSequenceKeypoint.new(0.5, T.Accent),
                ColorSequenceKeypoint.new(1, DarkenColor(T.Accent, 0.55)),
            })
        end)
    end

    local BrandTitle = Create("TextLabel", {
        Name = "BrandTitle",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(52, 0),
        Size = UDim2.new(1, -94, 1, 0),
        FontFace = Uranium.Fonts.Bold,
        Text = windowTitle,
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 7,
        Parent = BrandHeader,
    })
    Uranium:_BindTheme(BrandTitle, "TextColor3", "TextPrimary")

    local CollapseBtn = Create("TextButton", {
        Name = "CollapseButton",
        BackgroundColor3 = Uranium.Theme.ElementBg,
        BackgroundTransparency = 0.4,
        Position = UDim2.new(1, -40, 0.5, -13),
        Size = UDim2.fromOffset(26, 26),
        Text = "",
        AutoButtonColor = false,
        ZIndex = 7,
        Parent = BrandHeader,
    })
    AddCorner(CollapseBtn, 7)
    local CollapseStroke = AddStroke(CollapseBtn, Uranium.Theme.ElementStroke, 1, 0.4)
    Uranium:_BindTheme(CollapseBtn, "BackgroundColor3", "ElementBg")
    Uranium:_BindTheme(CollapseStroke, "Color", "ElementStroke")

    local CollapseIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 8,
        Parent = CollapseBtn,
    })
    ApplyIcon(CollapseIcon, "panel-left", Uranium.Theme.TextSecondary)

    local SidebarScroll = Create("ScrollingFrame", {
        Name = "TabScroll",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 58),
        Size = UDim2.new(1, 0, 1, -138),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Color3.fromRGB(65, 70, 65),
        Active = true,
        ZIndex = 6,
        Parent = Sidebar,
    }, {
        Create("UIPadding", {
            PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 10),
            PaddingTop = UDim.new(0, 2),
            PaddingBottom = UDim.new(0, 10),
        }),
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 4),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    -- ========================================================================
    -- SIDEBAR BOTTOM USER/GAME ACCOUNT FOOTER + INTERACTIVE 3-DOTS POPOVER
    -- ========================================================================
    local UserFooter = Create("Frame", {
        Name = "UserFooter",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 1, -78),
        Size = UDim2.new(1, 0, 0, 78),
        ZIndex = 6,
        Parent = Sidebar,
    })

    local FooterDiv = Create("Frame", {
        Name = "Divider",
        BackgroundColor3 = Uranium.Theme.SidebarStroke,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -24, 0, 1),
        ZIndex = 6,
        Parent = UserFooter,
    })
    Uranium:_BindTheme(FooterDiv, "BackgroundColor3", "SidebarStroke")

    local UserAccountHeading = Create("TextLabel", {
        Name = "UserHeading",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(14, 10),
        Size = UDim2.new(1, -28, 0, 14),
        FontFace = Uranium.Fonts.Medium,
        Text = "User Account",
        TextColor3 = Uranium.Theme.TextMuted,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 7,
        Parent = UserFooter,
    })
    Uranium:_BindTheme(UserAccountHeading, "TextColor3", "TextMuted")

    local AvatarFrame = Create("ImageLabel", {
        Name = "Avatar",
        BackgroundColor3 = Uranium.Theme.ElementBg,
        Position = UDim2.fromOffset(14, 32),
        Size = UDim2.fromOffset(34, 34),
        Image = "",
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 7,
        Parent = UserFooter,
    })
    AddCorner(AvatarFrame, 10)
    local AvatarStroke = AddStroke(AvatarFrame, Uranium.Theme.ElementStroke, 1)
    Uranium:_BindTheme(AvatarFrame, "BackgroundColor3", "ElementBg")
    Uranium:_BindTheme(AvatarStroke, "Color", "ElementStroke")

    local UserInfoBox = Create("Frame", {
        Name = "UserInfo",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(56, 33),
        Size = UDim2.new(1, -92, 0, 32),
        ZIndex = 7,
        Parent = UserFooter,
    })

    local FooterNameLabel = Create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 16),
        FontFace = Uranium.Fonts.Bold,
        Text = (LocalPlayer and LocalPlayer.DisplayName) or "Player",
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 7,
        Parent = UserInfoBox,
    })
    Uranium:_BindTheme(FooterNameLabel, "TextColor3", "TextPrimary")

    local FooterIdLabel = Create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 16),
        Size = UDim2.new(1, 0, 0, 14),
        FontFace = Uranium.Fonts.Regular,
        Text = (LocalPlayer and ("#USR-" .. tostring(LocalPlayer.UserId))) or "#USR-0000",
        TextColor3 = Uranium.Theme.TextMuted,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 7,
        Parent = UserInfoBox,
    })
    Uranium:_BindTheme(FooterIdLabel, "TextColor3", "TextMuted")

    local UserMoreBtn = Create("TextButton", {
        Name = "UserMore",
        BackgroundColor3 = Uranium.Theme.ElementBg,
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -34, 0, 35),
        Size = UDim2.fromOffset(26, 26),
        Text = "",
        AutoButtonColor = false,
        ZIndex = 7,
        Parent = UserFooter,
    })
    AddCorner(UserMoreBtn, 7)

    local UserMoreIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(15, 15),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 8,
        Parent = UserMoreBtn,
    })
    ApplyIcon(UserMoreIcon, "more-vertical", Uranium.Theme.TextMuted)

    local FooterState = {
        Mode = "User",
        CensorName = false,
        CensorId = false,
        UserThumb = "",
        UserName = (LocalPlayer and LocalPlayer.DisplayName) or "Player",
        UserIdStr = (LocalPlayer and tostring(LocalPlayer.UserId)) or "0",
        GameThumb = (game.GameId and game.GameId > 0)
            and ("rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150")
            or ("rbxthumb://type=Asset&id=" .. tostring(game.PlaceId) .. "&w=150&h=150"),
        GameName = "Roblox Experience",
        PlaceIdStr = tostring(game.PlaceId or 0),
    }

    local function RefreshFooterDisplay()
        if FooterState.Mode == "User" then
            UserAccountHeading.Text = "User Account"
            AvatarFrame.Image = FooterState.UserThumb
            FooterNameLabel.Text = FooterState.CensorName and "••••••••" or FooterState.UserName
            FooterIdLabel.Text = FooterState.CensorId and "#USR-••••••" or ("#USR-" .. FooterState.UserIdStr)
        else
            UserAccountHeading.Text = "Current Game"
            AvatarFrame.Image = FooterState.GameThumb
            FooterNameLabel.Text = FooterState.CensorName and "••••••••" or FooterState.GameName
            FooterIdLabel.Text = FooterState.CensorId and "#PID-••••••" or ("#PID-" .. FooterState.PlaceIdStr)
        end
    end

    task.spawn(function()
        if LocalPlayer then
            local ok, thumb = pcall(function()
                return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
            end)
            if ok and thumb then
                FooterState.UserThumb = thumb
                RefreshFooterDisplay()
            end
        end
    end)

    task.spawn(function()
        if game.PlaceId and game.PlaceId > 0 then
            local ok, info = pcall(function()
                return MarketplaceService:GetProductInfo(game.PlaceId)
            end)
            if ok and info and info.Name then
                FooterState.GameName = info.Name
                RefreshFooterDisplay()
            end
        end
    end)

    local AccountMenu = Create("Frame", {
        Name = "AccountPopover",
        BackgroundColor3 = Uranium.Theme.CardBg,
        Position = UDim2.new(0, 16, 1, -86),
        AnchorPoint = Vector2.new(0, 1),
        Size = UDim2.fromOffset(204, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Active = true,
        Visible = false,
        ZIndex = 60,
        Parent = WindowSurface,
    }, {
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 8),
            PaddingBottom = UDim.new(0, 8),
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8),
        }),
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 4),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    AddCorner(AccountMenu, 12)
    local AccountMenuStroke = AddStroke(AccountMenu, Uranium.Theme.ElementStroke, 1)
    Uranium:_BindTheme(AccountMenu, "BackgroundColor3", "CardBg")
    Uranium:_BindTheme(AccountMenuStroke, "Color", "ElementStroke")

    local menuUpdaters = {}
    local function RefreshAccountMenuUI()
        for _, fn in ipairs(menuUpdaters) do
            fn()
        end
    end

    local function AddPopoverHeader(text, order)
        local lbl = Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            FontFace = Uranium.Fonts.Bold,
            Text = text,
            TextColor3 = Uranium.Theme.TextMuted,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = order,
            ZIndex = 61,
            Parent = AccountMenu,
        }, {
            Create("UIPadding", { PaddingLeft = UDim.new(0, 6) }),
        })
        Uranium:_BindTheme(lbl, "TextColor3", "TextMuted")
    end

    local function AddPopoverDivider(order)
        local d = Create("Frame", {
            BackgroundColor3 = Uranium.Theme.CardStroke,
            BackgroundTransparency = 0.35,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 1),
            LayoutOrder = order,
            ZIndex = 61,
            Parent = AccountMenu,
        })
        Uranium:_BindTheme(d, "BackgroundColor3", "CardStroke")
    end

    local function AddPopoverOption(labelText, iconName, order, isActiveFn, onClick)
        local btn = Create("TextButton", {
            BackgroundColor3 = Uranium.Theme.ElementBg,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 28),
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = order,
            ZIndex = 61,
            Parent = AccountMenu,
        })
        AddCorner(btn, 7)

        local ico = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(8, 7),
            Size = UDim2.fromOffset(14, 14),
            ZIndex = 62,
            Parent = btn,
        })
        ApplyIcon(ico, iconName, Uranium.Theme.TextSecondary)

        local lbl = Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(28, 0),
            Size = UDim2.new(1, -52, 1, 0),
            FontFace = Uranium.Fonts.Medium,
            Text = labelText,
            TextColor3 = Uranium.Theme.TextSecondary,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 62,
            Parent = btn,
        })

        local check = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -22, 0.5, -7),
            Size = UDim2.fromOffset(14, 14),
            Visible = false,
            ZIndex = 62,
            Parent = btn,
        })
        ApplyIcon(check, "check", Uranium.Theme.Accent)

        local hoverTween = nil
        local isHovered = false

        local function SetBgTransparency(target, animated)
            if hoverTween then
                hoverTween:Cancel()
                hoverTween = nil
            end
            if animated then
                hoverTween = Tween(btn, 0.12, { BackgroundTransparency = target })
            else
                btn.BackgroundTransparency = target
            end
        end

        local function UpdateState(animated)
            local active = isActiveFn and isActiveFn() or false
            check.Visible = active
            check.ImageColor3 = Uranium.Theme.Accent
            lbl.TextColor3 = active and Uranium.Theme.TextPrimary or Uranium.Theme.TextSecondary
            ico.ImageColor3 = active and Uranium.Theme.Accent or Uranium.Theme.TextMuted
            btn.BackgroundColor3 = Uranium.Theme.ElementBg
            local targetAlpha = isHovered and 0.25 or (active and 0.45 or 1)
            SetBgTransparency(targetAlpha, animated == true)
        end

        table.insert(menuUpdaters, function()
            isHovered = false
            UpdateState(false)
        end)
        Uranium:_BindThemeCallback(btn, function()
            UpdateState(false)
        end)

        btn.MouseEnter:Connect(function()
            isHovered = true
            SetBgTransparency(0.25, true)
        end)
        btn.MouseLeave:Connect(function()
            isHovered = false
            UpdateState(true)
        end)
        btn.MouseButton1Click:Connect(function()
            onClick()
            RefreshFooterDisplay()
            RefreshAccountMenuUI()
        end)
    end

    AddPopoverHeader("DISPLAY MODE", 1)
    AddPopoverOption("User Profile", "user", 2, function() return FooterState.Mode == "User" end, function()
        FooterState.Mode = "User"
    end)
    AddPopoverOption("Current Game", "gamepad-2", 3, function() return FooterState.Mode == "Game" end, function()
        FooterState.Mode = "Game"
    end)

    AddPopoverDivider(4)
    AddPopoverHeader("PRIVACY / CENSOR", 5)
    AddPopoverOption("Censor Name", "eye-off", 6, function() return FooterState.CensorName end, function()
        FooterState.CensorName = not FooterState.CensorName
    end)
    AddPopoverOption("Censor ID", "hash", 7, function() return FooterState.CensorId end, function()
        FooterState.CensorId = not FooterState.CensorId
    end)
    AddPopoverOption("Censor Both", "shield", 8, function() return FooterState.CensorName and FooterState.CensorId end, function()
        local target = not (FooterState.CensorName and FooterState.CensorId)
        FooterState.CensorName = target
        FooterState.CensorId = target
    end)

    AddPopoverDivider(9)
    AddPopoverOption("Copy Current ID", "copy", 10, nil, function()
        local idVal = FooterState.Mode == "User" and FooterState.UserIdStr or FooterState.PlaceIdStr
        local label = FooterState.Mode == "User" and "User ID" or "Place ID"
        if setclipboard then
            pcall(setclipboard, idVal)
            Uranium:Notify({ Title = label .. " Copied", Content = "Copied #" .. idVal, Type = "Success", Duration = 2.5 })
        else
            Uranium:Notify({ Title = label, Content = "#" .. idVal, Type = "Info", Duration = 2.5 })
        end
        AccountMenu.Visible = false
    end)

    RefreshAccountMenuUI()

    local userMoreTween = nil
    UserMoreBtn.MouseEnter:Connect(function()
        if userMoreTween then userMoreTween:Cancel() end
        userMoreTween = Tween(UserMoreBtn, 0.12, { BackgroundTransparency = 0.45 })
        Tween(UserMoreIcon, 0.12, { ImageColor3 = Uranium.Theme.TextPrimary })
    end)
    UserMoreBtn.MouseLeave:Connect(function()
        if userMoreTween then userMoreTween:Cancel() end
        userMoreTween = Tween(UserMoreBtn, 0.12, { BackgroundTransparency = 1 })
        Tween(UserMoreIcon, 0.12, { ImageColor3 = Uranium.Theme.TextMuted })
    end)
    UserMoreBtn.MouseButton1Click:Connect(function()
        if CloseStatMenu then CloseStatMenu() end
        AccountMenu.Visible = not AccountMenu.Visible
        if AccountMenu.Visible then
            RefreshAccountMenuUI()
        end
    end)

    Track(UserInputService.InputBegan:Connect(function(inp)
        if AccountMenu.Visible and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
            local pos = inp.Position
            local mPos, mSize = AccountMenu.AbsolutePosition, AccountMenu.AbsoluteSize
            local bPos, bSize = UserMoreBtn.AbsolutePosition, UserMoreBtn.AbsoluteSize
            local insideMenu = pos.X >= mPos.X and pos.X <= mPos.X + mSize.X and pos.Y >= mPos.Y and pos.Y <= mPos.Y + mSize.Y
            local insideBtn = pos.X >= bPos.X and pos.X <= bPos.X + bSize.X and pos.Y >= bPos.Y and pos.Y <= bPos.Y + bSize.Y
            if not insideMenu and not insideBtn then
                AccountMenu.Visible = false
            end
        end
    end))

    -- ========================================================================
    -- SHARED POPOVER MENU FOR STAT CARDS (⋮)
    -- ========================================================================
    local StatMenu = Create("Frame", {
        Name = "StatCardPopover",
        BackgroundColor3 = Uranium.Theme.CardBg,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(204, 0),
        Active = true,
        Visible = false,
        ZIndex = 80,
        Parent = WindowSurface,
    }, {
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 7),
            PaddingBottom = UDim.new(0, 7),
            PaddingLeft = UDim.new(0, 7),
            PaddingRight = UDim.new(0, 7),
        }),
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 3),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    AddCorner(StatMenu, 12)
    local StatMenuStroke = AddStroke(StatMenu, Uranium.Theme.ElementStroke, 1)
    Uranium:_BindTheme(StatMenu, "BackgroundColor3", "CardBg")
    Uranium:_BindTheme(StatMenuStroke, "Color", "ElementStroke")

    local currentStatAnchor = nil
    local statMenuNodes = {}
    local lastStatOpenTick = 0

    CloseStatMenu = function()
        StatMenu.Visible = false
        currentStatAnchor = nil
    end

    local function OpenStatMenu(anchorBtn, itemsSource)
        if StatMenu.Visible and currentStatAnchor == anchorBtn then
            CloseStatMenu()
            return
        end

        AccountMenu.Visible = false

        for _, node in ipairs(statMenuNodes) do
            node:Destroy()
        end
        table.clear(statMenuNodes)

        local items = itemsSource
        if type(itemsSource) == "function" then
            local ok, res = pcall(itemsSource)
            items = ok and res or nil
        end

        if type(items) ~= "table" or #items == 0 then
            CloseStatMenu()
            return
        end

        local optionRefreshes = {}
        local totalH = 14
        local itemCount = 0

        for idx, item in ipairs(items) do
            itemCount += 1
            if itemCount > 1 then
                totalH += 3
            end

            if item.Divider then
                totalH += 1
                local d = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.CardStroke,
                    BackgroundTransparency = 0.35,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 1),
                    LayoutOrder = idx,
                    ZIndex = 81,
                    Parent = StatMenu,
                })
                table.insert(statMenuNodes, d)
            elseif item.Header then
                totalH += 16
                local hLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = tostring(item.Header),
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    LayoutOrder = idx,
                    ZIndex = 81,
                    Parent = StatMenu,
                }, {
                    Create("UIPadding", { PaddingLeft = UDim.new(0, 6) }),
                })
                table.insert(statMenuNodes, hLbl)
            else
                totalH += 28
                local isDanger = (item.Style == "Danger")
                local btn = Create("TextButton", {
                    BackgroundColor3 = isDanger and Color3.fromRGB(78, 30, 30) or Uranium.Theme.ElementBg,
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 28),
                    Text = "",
                    AutoButtonColor = false,
                    LayoutOrder = idx,
                    ZIndex = 81,
                    Parent = StatMenu,
                })
                AddCorner(btn, 7)

                local ico = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(8, 7),
                    Size = UDim2.fromOffset(14, 14),
                    ZIndex = 82,
                    Parent = btn,
                })
                local hasIcon = item.Icon and ApplyIcon(ico, item.Icon, isDanger and Uranium.Theme.Negative or Uranium.Theme.TextMuted)
                local txtOffset = hasIcon and 28 or 10

                local lbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(txtOffset, 0),
                    Size = UDim2.new(1, -(txtOffset + 22), 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = tostring(item.Title or "Action"),
                    TextColor3 = isDanger and Uranium.Theme.Negative or Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 82,
                    Parent = btn,
                })

                local check = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -20, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    Visible = false,
                    ZIndex = 82,
                    Parent = btn,
                })
                ApplyIcon(check, "check", Uranium.Theme.Accent)

                local hoverTween = nil
                local isHovered = false

                local function SetAlpha(target, anim)
                    if hoverTween then
                        hoverTween:Cancel()
                        hoverTween = nil
                    end
                    if anim then
                        hoverTween = Tween(btn, 0.12, { BackgroundTransparency = target })
                    else
                        btn.BackgroundTransparency = target
                    end
                end

                local function UpdateItem(anim)
                    local checked = false
                    if type(item.Checked) == "function" then
                        local ok, res = pcall(item.Checked)
                        checked = ok and (res == true)
                    elseif item.Checked == true then
                        checked = true
                    end
                    check.Visible = checked
                    check.ImageColor3 = Uranium.Theme.Accent
                    if not isDanger then
                        lbl.TextColor3 = checked and Uranium.Theme.TextPrimary or Uranium.Theme.TextSecondary
                        if hasIcon then
                            ico.ImageColor3 = checked and Uranium.Theme.Accent or Uranium.Theme.TextMuted
                        end
                    end
                    SetAlpha(isHovered and 0.25 or (checked and 0.48 or 1), anim == true)
                end

                table.insert(optionRefreshes, UpdateItem)
                UpdateItem(false)

                btn.MouseEnter:Connect(function()
                    isHovered = true
                    SetAlpha(0.25, true)
                end)
                btn.MouseLeave:Connect(function()
                    isHovered = false
                    UpdateItem(true)
                end)
                btn.MouseButton1Click:Connect(function()
                    if item.Callback then
                        task.spawn(item.Callback)
                    end
                    if item.KeepOpen then
                        task.defer(function()
                            for _, fn in ipairs(optionRefreshes) do
                                fn(false)
                            end
                        end)
                    else
                        CloseStatMenu()
                    end
                end)

                table.insert(statMenuNodes, btn)
            end
        end

        local scale = math.max(UIScale.Scale, 0.01)
        local winW = WindowSurface.AbsoluteSize.X / scale
        local winH = WindowSurface.AbsoluteSize.Y / scale
        local relX = (anchorBtn.AbsolutePosition.X + anchorBtn.AbsoluteSize.X - WindowSurface.AbsolutePosition.X) / scale
        local relY = (anchorBtn.AbsolutePosition.Y + anchorBtn.AbsoluteSize.Y - WindowSurface.AbsolutePosition.Y) / scale + 6

        relX = math.clamp(relX, 214, winW - 10)
        relY = math.clamp(relY, 10, math.max(10, winH - totalH - 10))

        StatMenu.Size = UDim2.fromOffset(204, totalH)
        StatMenu.Position = UDim2.fromOffset(relX, relY)
        currentStatAnchor = anchorBtn
        lastStatOpenTick = os.clock()
        StatMenu.Visible = true
    end

    Track(UserInputService.InputBegan:Connect(function(inp)
        if not StatMenu.Visible then return end
        if os.clock() - lastStatOpenTick < 0.1 then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            local pos = inp.Position
            local mPos, mSize = StatMenu.AbsolutePosition, StatMenu.AbsoluteSize
            local insideMenu = pos.X >= mPos.X and pos.X <= mPos.X + mSize.X and pos.Y >= mPos.Y and pos.Y <= mPos.Y + mSize.Y
            local insideAnchor = false
            if currentStatAnchor then
                local bPos, bSize = currentStatAnchor.AbsolutePosition, currentStatAnchor.AbsoluteSize
                insideAnchor = pos.X >= bPos.X and pos.X <= bPos.X + bSize.X and pos.Y >= bPos.Y and pos.Y <= bPos.Y + bSize.Y
            end
            if not insideMenu and not insideAnchor then
                CloseStatMenu()
            end
        end
    end))

    -- ========================================================================
    -- RIGHT WORKSPACE AREA (Fixed TopBar + Dynamic Tab Pages)
    -- ========================================================================
    local Workspace = Create("Frame", {
        Name = "Workspace",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(sidebarExpandedW + 22, 10),
        Size = UDim2.new(1, -(sidebarExpandedW + 32), 1, -20),
        ZIndex = 5,
        Parent = WindowSurface,
    })

    local TopBar = Create("TextButton", {
        Name = "TopBar",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 52),
        Text = "",
        AutoButtonColor = false,
        Active = true,
        Selectable = false,
        ZIndex = 6,
        Parent = Workspace,
    })

    local PageTitle = Create("TextLabel", {
        Name = "PageTitle",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(2, 0),
        Size = UDim2.new(1, -380, 1, 0),
        FontFace = Uranium.Fonts.Bold,
        Text = "",
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 22,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 6,
        Parent = TopBar,
    })
    Uranium:_BindTheme(PageTitle, "TextColor3", "TextPrimary")

    local TopRight = Create("Frame", {
        Name = "TopRight",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, 0, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(365, 38),
        ZIndex = 7,
        Parent = TopBar,
    }, {
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local SearchPill = Create("Frame", {
        Name = "SearchPill",
        BackgroundColor3 = Uranium.Theme.CardBg,
        Size = UDim2.fromOffset(224, 36),
        Active = true,
        LayoutOrder = 1,
        ZIndex = 7,
        Parent = TopRight,
    })
    AddCorner(SearchPill, 18)
    local SearchStroke = AddStroke(SearchPill, Uranium.Theme.CardStroke, 1)
    Uranium:_BindTheme(SearchPill, "BackgroundColor3", "CardBg")
    Uranium:_BindTheme(SearchStroke, "Color", "CardStroke")

    local SearchIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.fromOffset(15, 15),
        ZIndex = 8,
        Parent = SearchPill,
    })
    ApplyIcon(SearchIcon, "search", Uranium.Theme.TextMuted)

    local SearchBox = Create("TextBox", {
        Name = "SearchInput",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(34, 0),
        Size = UDim2.new(1, -60, 1, 0),
        FontFace = Uranium.Fonts.Regular,
        PlaceholderText = "Search anything",
        PlaceholderColor3 = Uranium.Theme.TextMuted,
        Text = "",
        TextColor3 = Uranium.Theme.TextPrimary,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        ZIndex = 8,
        Parent = SearchPill,
    })
    Uranium:_BindTheme(SearchBox, "TextColor3", "TextPrimary")

    local ClearSearchBtn = Create("TextButton", {
        Name = "ClearSearch",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -26, 0.5, -10),
        Size = UDim2.fromOffset(20, 20),
        Text = "",
        Visible = false,
        AutoButtonColor = false,
        ZIndex = 8,
        Parent = SearchPill,
    })
    local ClearSearchIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(13, 13),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 9,
        Parent = ClearSearchBtn,
    })
    ApplyIcon(ClearSearchIcon, "x", Uranium.Theme.TextMuted)

    local function CreateTopIconButton(iconName, order, hoverColorKey, onClick)
        local btn = Create("TextButton", {
            BackgroundColor3 = Uranium.Theme.CardBg,
            Size = UDim2.fromOffset(36, 36),
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = order,
            ZIndex = 7,
            Parent = TopRight,
        })
        AddCorner(btn, 18)
        local st = AddStroke(btn, Uranium.Theme.CardStroke, 1)
        Uranium:_BindTheme(btn, "BackgroundColor3", "CardBg")
        Uranium:_BindTheme(st, "Color", "CardStroke")

        local img = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(16, 16),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            ZIndex = 8,
            Parent = btn,
        })
        ApplyIcon(img, iconName, Uranium.Theme.TextSecondary)

        btn.MouseEnter:Connect(function()
            Tween(btn, 0.14, { BackgroundColor3 = Uranium.Theme.CardHover })
            Tween(img, 0.14, { ImageColor3 = Uranium.Theme[hoverColorKey] or Uranium.Theme.TextPrimary })
            Tween(st, 0.14, { Color = Uranium.Theme.ElementStroke })
        end)
        btn.MouseLeave:Connect(function()
            Tween(btn, 0.14, { BackgroundColor3 = Uranium.Theme.CardBg })
            Tween(img, 0.14, { ImageColor3 = Uranium.Theme.TextSecondary })
            Tween(st, 0.14, { Color = Uranium.Theme.CardStroke })
        end)
        btn.MouseButton1Click:Connect(function()
            PulseClick(btn)
            if onClick then onClick() end
        end)
        return btn
    end

    local PagesHolder = Create("Frame", {
        Name = "PagesHolder",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 60),
        Size = UDim2.new(1, 0, 1, -60),
        ClipsDescendants = true,
        ZIndex = 5,
        Parent = Workspace,
    })

    -- ========================================================================
    -- SMOOTH WINDOW DRAGGING (Sidebar + TopBar)
    -- ========================================================================
    local dragging = false
    local dragMoved = false
    local dragStart, startPos

    local function BindDragHandle(handle)
        handle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                local bucket = ActiveTweens[MainFrame]
                if bucket and bucket.Position then
                    pcall(function() bucket.Position:Cancel() end)
                    bucket.Position = nil
                end
                dragging = true
                dragMoved = false
                dragStart = input.Position
                startPos = MainFrame.Position
            end
        end)
    end

    BindDragHandle(Sidebar)
    BindDragHandle(TopBar)

    Track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            if not dragMoved and delta.Magnitude > 2 then
                dragMoved = true
            end
            if dragMoved then
                MainFrame.Position = UDim2.new(
                    startPos.X.Scale,
                    startPos.X.Offset + delta.X,
                    startPos.Y.Scale,
                    startPos.Y.Offset + delta.Y
                )
            end
        end
    end))

    Track(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            local wasMoved = dragMoved
            dragging = false
            dragMoved = false
            if wasMoved and ClampMainFrameToViewport then
                ClampMainFrameToViewport(true)
            end
        end
    end))

    -- ========================================================================
    -- WINDOW CONTROLLER + REAL ACTIVE MODULES TRACKER
    -- ========================================================================
    local Window = {
        _Tabs = {},
        _Categories = {},
        _ActiveTab = nil,
        _CategoryOrder = 0,
        _Keybinds = {},
        _Modules = {},
        _ModuleListeners = {},
        _Unloaded = false,
        _ConnectionManager = ConnectionManager,
        _Events = {},
        _PluginNames = {},
        _Commands = {},
        MainFrame = MainFrame,
        ScreenGui = ScreenGui,
        ToggleKey = toggleKey,
        AlwaysOnTop = config.AlwaysOnTop == true,
        SidebarCollapsed = false,
    }

    function Window:SetSize(size)
        if self._Unloaded or typeof(size) ~= "UDim2" then return false end
        MainFrame.Size = size
        if ClampMainFrameToViewport then ClampMainFrameToViewport(true) end
        self._Size = size
        return true
    end

    function Window:GetSize()
        return MainFrame.Size
    end

    function Window:SetPosition(position)
        if self._Unloaded or typeof(position) ~= "UDim2" then return false end
        MainFrame.Position = position
        if ClampMainFrameToViewport then ClampMainFrameToViewport(true) end
        self._Position = position
        return true
    end

    function Window:GetPosition()
        return MainFrame.Position
    end

    function Window:SetAlwaysOnTop(enabled)
        if self._Unloaded then return false end
        self.AlwaysOnTop = enabled == true
        ScreenGui.DisplayOrder = self.AlwaysOnTop and 10000 or 100
        return true
    end

    function Window:GetAlwaysOnTop()
        return self.AlwaysOnTop == true
    end

    function Window:SetToggleKey(key)
        if self._Unloaded then return false end
        if key ~= nil and typeof(key) ~= "EnumItem" then return false end
        toggleKey = key
        self.ToggleKey = key
        return true
    end

    function Window:GetToggleKey()
        return toggleKey
    end

    function Window:SetSidebarCollapsed(state)
        if self._Unloaded then return false end
        SetSidebarCollapsed(state == true)
        self.SidebarCollapsed = state == true
        return true
    end

    function Window:IsSidebarCollapsed()
        return sidebarCollapsed == true
    end

    function Window:SetCompact(state)
        return self:SetSidebarCollapsed(state)
    end

    function Window:SetSidebarWidth(width)
        local nextWidth = tonumber(width)
        if self._Unloaded or not nextWidth then return false end
        sidebarExpandedW = math.clamp(nextWidth, 150, 360)
        if not sidebarCollapsed then SetSidebarCollapsed(false) end
        return sidebarExpandedW
    end

    function Window:GetSidebarWidth()
        return sidebarExpandedW
    end

    function Window:SetTitle(text)
        if self._Unloaded then return false end
        windowTitle = tostring(text or "")
        if BrandTitle then BrandTitle.Text = windowTitle end
        return true
    end

    function Window:GetTitle()
        return windowTitle
    end

    function Window:_Emit(eventName, ...)
        Uranium:Emit(eventName, ...)
        local signal = self._Events and self._Events[eventName]
        if signal then signal:Fire(...) end
    end

    function Window:On(eventName, callback)
        self._Events = self._Events or {}
        self._Events[eventName] = self._Events[eventName] or CreateSignal("Window." .. eventName)
        return self._Events[eventName]:Connect(callback)
    end
    function Window:OnUnload(callback) return self:On("Unload", callback) end

    function Window:LoadPlugin(name, plugin)
        local ok, message = Uranium:RegisterPlugin(name, plugin)
        if ok then table.insert(self._PluginNames, name) end
        return ok, message
    end

    function Window:UnloadPlugin(name)
        for index = #self._PluginNames, 1, -1 do
            if self._PluginNames[index] == name then table.remove(self._PluginNames, index) end
        end
        return Uranium:UnregisterPlugin(name)
    end

    function Window:CreateDialog(cfg)
        cfg = cfg or {}
        if self._Unloaded then return nil end

        -- A single dialog is allowed across the whole Uranium runtime, not just
        -- per Window instance. This prevents stacking when scripts create more
        -- than one Window or call CreateDialog through different window handles.
        GlobalEnv.__URANIUM_DIALOG_REQUEST_TOKEN = (GlobalEnv.__URANIUM_DIALOG_REQUEST_TOKEN or 0) + 1
        local requestToken = GlobalEnv.__URANIUM_DIALOG_REQUEST_TOKEN
        local previousDialog = GlobalEnv.__URANIUM_ACTIVE_DIALOG
        if previousDialog then
            previousDialog:Close("Replaced", true)
        end
        -- OnClose listeners can open another dialog recursively. The latest request wins.
        if self._Unloaded then return nil end
        if GlobalEnv.__URANIUM_DIALOG_REQUEST_TOKEN ~= requestToken then
            return GlobalEnv.__URANIUM_ACTIVE_DIALOG
        end

        local buttons = cfg.Buttons or {
            { Title = cfg.ConfirmText or "Confirm", Primary = true, Callback = cfg.OnConfirm },
            { Title = cfg.CancelText or "Cancel", Callback = cfg.OnCancel },
        }
        local buttonGap = 8
        local hasCustomContent = type(cfg.Content) == "function"

        local function MeasureDialogText(text, textSize, maxWidth)
            text = tostring(text or "")
            if text == "" then return Vector2.new(0, 0) end

            local width = tonumber(maxWidth) or 10000
            local ok, bounds = pcall(function()
                return TextService:GetTextSize(
                    text,
                    textSize,
                    Enum.Font.Roboto,
                    Vector2.new(width, 100000)
                )
            end)
            if ok and typeof(bounds) == "Vector2" then
                return bounds
            end

            local longestLine = 0
            local lineCount = 0
            for line in (text .. "\n"):gmatch("(.-)\n") do
                local lineWidth = #line * textSize * 0.54
                longestLine = math.max(longestLine, lineWidth)
                lineCount = lineCount + math.max(1, math.ceil(lineWidth / math.max(width, 1)))
            end
            return Vector2.new(math.min(longestLine, width), math.max(1, lineCount) * textSize * 1.25)
        end

        local overlay = Create("Frame", {
            Name = "UraniumDialogOverlay", BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            ZIndex = 150, Parent = ScreenGui,
        })
        local panel = Create("Frame", {
            Name = "UraniumDialog", AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 190),
            BackgroundColor3 = Uranium.Theme.CardBg, ZIndex = 151, Parent = overlay,
        })
        AddCorner(panel, 14)
        local panelStroke = AddStroke(panel, Uranium.Theme.CardStroke, 1)
        local panelScale = Create("UIScale", { Scale = 0.94, Parent = panel })
        Uranium:_BindTheme(panel, "BackgroundColor3", "CardBg")
        Uranium:_BindTheme(panelStroke, "Color", "CardStroke")

        local title = Create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 16),
            Size = UDim2.new(1, -64, 0, 24), FontFace = Uranium.Fonts.Bold,
            Text = tostring(cfg.Title or "Confirmation"), TextColor3 = Uranium.Theme.TextPrimary,
            TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 152, Parent = panel,
        })
        Uranium:_BindTheme(title, "TextColor3", "TextPrimary")

        local description = Create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 48),
            Size = UDim2.new(1, -36, 0, 18), FontFace = Uranium.Fonts.Regular,
            Text = tostring(cfg.Description or ""), TextColor3 = Uranium.Theme.TextSecondary,
            TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 152, Parent = panel,
        })
        Uranium:_BindTheme(description, "TextColor3", "TextSecondary")

        local content = Create("Frame", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 78),
            Size = UDim2.new(1, -36, 0, hasCustomContent and 66 or 0),
            Visible = hasCustomContent, ZIndex = 152, Parent = panel,
        })

        local buttonHolder = Create("Frame", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 0),
            Size = UDim2.new(1, -36, 0, 30), ZIndex = 152, Parent = panel,
        })

        local dialog = { Closed = false, Frame = panel, Content = content, _Window = self, _Overlay = overlay }
        self._ActiveDialog = dialog
        GlobalEnv.__URANIUM_ACTIVE_DIALOG = dialog

        function dialog:_DestroyOverlay()
            if self._OverlayDestroyed then return end
            self._OverlayDestroyed = true
            CancelTweensUnder(overlay)
            if overlay and overlay.Parent then overlay:Destroy() end
            if self._Window._ActiveDialog == self then
                self._Window._ActiveDialog = nil
            end
            if GlobalEnv.__URANIUM_ACTIVE_DIALOG == self then
                GlobalEnv.__URANIUM_ACTIVE_DIALOG = nil
            end
        end

        local closeButton = Create("TextButton", {
            BackgroundTransparency = 1, Position = UDim2.new(1, -34, 0, 10),
            Size = UDim2.fromOffset(24, 24), Text = "×", FontFace = Uranium.Fonts.Regular,
            TextColor3 = Uranium.Theme.TextMuted, TextSize = 20, ZIndex = 153, Parent = panel,
        })
        Uranium:_BindTheme(closeButton, "TextColor3", "TextMuted")

        local buttonInstances = {}
        local widestButtonText = 0
        for index, buttonCfg in ipairs(buttons) do
            local buttonText = tostring(buttonCfg.Title or ("Action " .. index))
            widestButtonText = math.max(widestButtonText, MeasureDialogText(buttonText, 12, 10000).X)
            local button = Create("TextButton", {
                BackgroundColor3 = buttonCfg.Primary and Uranium.Theme.Accent or Uranium.Theme.InputBg,
                Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(72, 30),
                Text = buttonText, FontFace = Uranium.Fonts.Medium,
                TextColor3 = buttonCfg.Primary and GetContrastColor(Uranium.Theme.Accent) or Uranium.Theme.TextPrimary,
                TextSize = 12, TextWrapped = false, ZIndex = 153, Parent = buttonHolder,
            })
            AddCorner(button, 7)
            if buttonCfg.Primary then Uranium:_BindTheme(button, "BackgroundColor3", "Accent") end
            button.MouseButton1Click:Connect(function()
                if buttonCfg.Callback then Uranium:SafeCallback("Dialog.Button", buttonCfg.Callback, dialog) end
                dialog:Close(buttonCfg.Title or index)
            end)
            table.insert(buttonInstances, button)
        end

        local function LayoutDialog()
            local titleText = tostring(title.Text or "")
            local descriptionText = tostring(description.Text or "")
            local titleNaturalWidth = MeasureDialogText(titleText, 16, 10000).X
            local descriptionNaturalWidth = MeasureDialogText(descriptionText, 12, 10000).X
            local buttonsNeededWidth = (#buttonInstances > 0)
                and ((widestButtonText + 28) * #buttonInstances + buttonGap * math.max(#buttonInstances - 1, 0) + 36)
                or 0

            -- Keep short dialogs compact while allowing longer text and button labels to breathe.
            local panelWidth = math.clamp(math.max(
                280,
                titleNaturalWidth + 76,
                descriptionNaturalWidth + 36,
                buttonsNeededWidth,
                hasCustomContent and 360 or 0
            ), 280, 480)

            local titleWidth = math.max(120, panelWidth - 64)
            local titleBounds = MeasureDialogText(titleText, 16, titleWidth)
            local titleHeight = math.max(24, math.ceil(titleBounds.Y) + 2)
            title.Position = UDim2.fromOffset(18, 16)
            title.Size = UDim2.new(1, -64, 0, titleHeight)

            local hasDescription = descriptionText ~= ""
            local descriptionTop = 16 + titleHeight + (hasDescription and 8 or 0)
            local descriptionHeight = 0
            if hasDescription then
                local descriptionBounds = MeasureDialogText(descriptionText, 12, panelWidth - 36)
                descriptionHeight = math.max(18, math.ceil(descriptionBounds.Y) + 3)
                description.Visible = true
            else
                description.Visible = false
            end
            description.Position = UDim2.fromOffset(18, descriptionTop)
            description.Size = UDim2.new(1, -36, 0, descriptionHeight)

            local bodyBottom = hasDescription and (descriptionTop + descriptionHeight) or (16 + titleHeight)
            if hasCustomContent then
                local contentTop = bodyBottom + 12
                content.Position = UDim2.fromOffset(18, contentTop)
                content.Size = UDim2.new(1, -36, 0, 66)
                bodyBottom = contentTop + 66
            else
                content.Visible = false
                content.Size = UDim2.new(1, -36, 0, 0)
            end

            local buttonTop = bodyBottom + 20
            local panelHeight = math.ceil(buttonTop + 30 + 16)
            panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
            buttonHolder.Position = UDim2.fromOffset(18, buttonTop)
            buttonHolder.Size = UDim2.new(1, -36, 0, 30)

            local buttonCount = #buttonInstances
            if buttonCount > 0 then
                local availableWidth = panelWidth - 36 - buttonGap * math.max(buttonCount - 1, 0)
                local buttonWidth = math.max(72, availableWidth / buttonCount)
                for index, button in ipairs(buttonInstances) do
                    button.Position = UDim2.fromOffset((index - 1) * (buttonWidth + buttonGap), 0)
                    button.Size = UDim2.fromOffset(buttonWidth, 30)
                end
            end
        end

        function dialog:SetTitle(text)
            title.Text = tostring(text or "")
            LayoutDialog()
        end
        function dialog:SetDescription(text)
            description.Text = tostring(text or "")
            LayoutDialog()
        end
        function dialog:Close(action, immediate)
            if self.Closed then
                if immediate then self:_DestroyOverlay() end
                return
            end
            self.Closed = true
            if type(cfg.OnClose) == "function" then Uranium:SafeCallback("Dialog.OnClose", cfg.OnClose, action) end
            self._Window:_Emit("DialogClosed", self, action)

            if immediate then
                self:_DestroyOverlay()
                return
            end

            Tween(overlay, 0.13, { BackgroundTransparency = 1 })
            TweenSpring(panelScale, 0.13, { Scale = 0.96 })
            task.delay(0.14, function()
                self:_DestroyOverlay()
            end)
        end

        closeButton.MouseButton1Click:Connect(function() dialog:Close("Close") end)
        LayoutDialog()
        Tween(overlay, 0.16, { BackgroundTransparency = 0.42 })
        TweenSpring(panelScale, 0.2, { Scale = 1 })

        if type(cfg.Content) == "function" then
            Uranium:SafeCallback("Dialog.Content", cfg.Content, content, dialog)
        end
        if not dialog.Closed then
            self:_Emit("DialogOpened", dialog)
        end
        return dialog
    end

    function Window:ShowDialog(cfg) return self:CreateDialog(cfg) end

    function Window:ShowContextMenu(items, position)
        if self._Unloaded or type(items) ~= "table" then return nil end
        if self._ContextMenu and self._ContextMenu.Destroy then self._ContextMenu:Destroy() end
        local point = typeof(position) == "Vector2" and position or UserInputService:GetMouseLocation()
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
        local menuHeight = math.max(38, (#items * 31) + 10)
        local menuX = math.clamp(point.X, 4, math.max(4, viewport.X - 200))
        local menuY = math.clamp(point.Y, 4, math.max(4, viewport.Y - menuHeight - 4))
        local menu = Create("Frame", {
            Name = "UraniumContextMenu", BackgroundColor3 = Uranium.Theme.CardBg,
            Position = UDim2.fromOffset(menuX, menuY), Size = UDim2.fromOffset(196, menuHeight),
            ZIndex = 240, Parent = ScreenGui,
        })
        AddCorner(menu, 10)
        local stroke = AddStroke(menu, Uranium.Theme.CardStroke, 1)
        Uranium:_BindTheme(menu, "BackgroundColor3", "CardBg")
        Uranium:_BindTheme(stroke, "Color", "CardStroke")
        Create("UIPadding", {
            PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5),
            PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), Parent = menu,
        })
        Create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = menu })
        local object = { Frame = menu, Destroyed = false }
        function object:Destroy()
            if self.Destroyed then return end
            self.Destroyed = true
            if Window._ContextDismissConnection then
                Window._ContextDismissConnection:Disconnect()
                Window._ContextDismissConnection = nil
            end
            if menu and menu.Parent then menu:Destroy() end
            if Window._ContextMenu == self then Window._ContextMenu = nil end
        end
        for index, item in ipairs(items) do
            if item.Divider then
                local line = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.CardStroke, BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 1), LayoutOrder = index, ZIndex = 241, Parent = menu,
                })
                Uranium:_BindTheme(line, "BackgroundColor3", "CardStroke")
            elseif item.Header then
                Create("TextLabel", {
                    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22),
                    FontFace = Uranium.Fonts.Bold, Text = tostring(item.Header),
                    TextColor3 = Uranium.Theme.TextMuted, TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = index,
                    ZIndex = 241, Parent = menu,
                })
            else
                local button = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.CardBg, BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 28), Text = tostring(item.Title or "Action"),
                    FontFace = Uranium.Fonts.Medium,
                    TextColor3 = item.Style == "Danger" and Uranium.Theme.Negative or Uranium.Theme.TextPrimary,
                    TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = index,
                    ZIndex = 241, Parent = menu,
                })
                Create("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = button })
                button.MouseEnter:Connect(function()
                    button.BackgroundTransparency = 0.75
                    button.BackgroundColor3 = Uranium.Theme.ElementHover
                end)
                button.MouseLeave:Connect(function() button.BackgroundTransparency = 1 end)
                button.MouseButton1Click:Connect(function()
                    if item.Callback then Uranium:SafeCallback("ContextMenu:" .. tostring(item.Title), item.Callback) end
                    if not item.KeepOpen then object:Destroy() end
                end)
            end
        end
        Window._ContextMenu = object
        Window._ContextDismissConnection = UserInputService.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.MouseButton2 then return end
            task.defer(function()
                if object.Destroyed or not menu.Parent then return end
                local mouse = UserInputService:GetMouseLocation()
                local p, s = menu.AbsolutePosition, menu.AbsoluteSize
                local inside = mouse.X >= p.X and mouse.X <= p.X + s.X and mouse.Y >= p.Y and mouse.Y <= p.Y + s.Y
                if not inside then object:Destroy() end
            end)
        end)
        return object
    end

    function Window:RegisterCommand(config)
        config = config or {}
        if type(config.Name) ~= "string" or config.Name == "" or type(config.Callback) ~= "function" then
            return nil, "Command requires Name and Callback"
        end
        local command = {
            Id = config.Id or (config.Name .. "_" .. tostring(#self._Commands + 1)),
            Name = config.Name,
            Description = config.Description or "",
            Category = config.Category or "General",
            Callback = config.Callback,
            Keywords = config.Keywords or "",
        }
        for _, existing in ipairs(self._Commands) do
            if existing.Id == command.Id then return nil, "Command ID already exists" end
        end
        table.insert(self._Commands, command)
        self:_Emit("CommandRegistered", command)
        local handle = { Command = command }
        function handle:Destroy()
            for index = #Window._Commands, 1, -1 do
                if Window._Commands[index] == command then table.remove(Window._Commands, index) break end
            end
            Window:_Emit("CommandUnregistered", command)
        end
        return handle
    end

    function Window:ExecuteCommand(identifier)
        for _, command in ipairs(self._Commands) do
            if command.Id == identifier or command.Name == identifier then
                return Uranium:SafeCallback("Command:" .. command.Name, command.Callback, self)
            end
        end
        return false, "Command not found"
    end

    function Window:CloseCommandPalette()
        if self._CommandPalette then
            local palette = self._CommandPalette
            self._CommandPalette = nil
            if palette.Destroy then palette:Destroy() end
        end
    end

    function Window:OpenCommandPalette()
        if self._Unloaded then return nil end
        self:CloseCommandPalette()

        local overlay = Create("Frame", {
            Name = "UraniumCommandPaletteOverlay",
            BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.48,
            Size = UDim2.fromScale(1, 1), ZIndex = 220, Parent = ScreenGui,
        })
        local panel = Create("Frame", {
            Name = "UraniumCommandPalette", AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 72), Size = UDim2.fromOffset(520, 430),
            BackgroundColor3 = Uranium.Theme.CardBg, ZIndex = 221, Parent = overlay,
        })
        AddCorner(panel, 13)
        local panelStroke = AddStroke(panel, Uranium.Theme.CardStroke, 1)
        Uranium:_BindTheme(panel, "BackgroundColor3", "CardBg")
        Uranium:_BindTheme(panelStroke, "Color", "CardStroke")
        local heading = Create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 13),
            Size = UDim2.new(1, -32, 0, 22), Text = "Command Palette",
            FontFace = Uranium.Fonts.Bold, TextColor3 = Uranium.Theme.TextPrimary,
            TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 222, Parent = panel,
        })
        Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
        local search = Create("TextBox", {
            BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.fromOffset(14, 43),
            Size = UDim2.new(1, -28, 0, 34), PlaceholderText = "Search commands...",
            Text = "", ClearTextOnFocus = false, FontFace = Uranium.Fonts.Regular,
            TextColor3 = Uranium.Theme.TextPrimary, PlaceholderColor3 = Uranium.Theme.TextMuted,
            TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 222, Parent = panel,
        })
        AddCorner(search, 7)
        Uranium:_BindTheme(search, "BackgroundColor3", "InputBg")
        Uranium:_BindTheme(search, "TextColor3", "TextPrimary")
        local scroll = Create("ScrollingFrame", {
            BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 86),
            Size = UDim2.new(1, -28, 1, -100), CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
            ScrollBarImageColor3 = Uranium.Theme.Accent, ZIndex = 222, Parent = panel,
        }, {
            Create("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
            Create("UIPadding", { PaddingBottom = UDim.new(0, 5) }),
        })
        local object = { Frame = overlay, Closed = false, Rows = {} }
        function object:Destroy()
            if self.Closed then return end
            self.Closed = true
            if self.EscapeConnection then self.EscapeConnection:Disconnect() end
            if self.SearchConnection then self.SearchConnection:Disconnect() end
            if Window._CommandPalette == self then Window._CommandPalette = nil end
            if overlay and overlay.Parent then overlay:Destroy() end
        end
        local commands = table.clone(self._Commands)
        table.insert(commands, {
            Id = "__uranium_disable_all", Name = "Disable All Modules",
            Description = "Turn off every active script module", Category = "Built-in",
            Callback = function() self:DisableAllModules() end,
        })
        table.insert(commands, {
            Id = "__uranium_toggle_window", Name = "Toggle Window",
            Description = "Show or hide the Uranium interface", Category = "Built-in",
            Callback = function() self:Toggle() end,
        })
        for _, tab in ipairs(self._Tabs) do
            table.insert(commands, {
                Id = "__tab_" .. tostring(tab._Name), Name = "Go to " .. tostring(tab._Name),
                Description = "Open the " .. tostring(tab._Name) .. " tab", Category = "Navigation",
                Callback = function() tab:Select() end,
            })
        end
        local function refresh()
            for _, row in ipairs(object.Rows) do if row and row.Parent then row:Destroy() end end
            table.clear(object.Rows)
            local query = string.lower(search.Text or "")
            local order = 0
            for _, command in ipairs(commands) do
                local searchable = string.lower(command.Name .. " " .. command.Description .. " " .. command.Category .. " " .. tostring(command.Keywords or ""))
                if query == "" or string.find(searchable, query, 1, true) then
                    order += 1
                    local row = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.ElementBg, BackgroundTransparency = 0.45,
                        Size = UDim2.new(1, 0, 0, 48), Text = "", AutoButtonColor = false,
                        LayoutOrder = order, ZIndex = 223, Parent = scroll,
                    })
                    AddCorner(row, 7)
                    local name = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 5),
                        Size = UDim2.new(1, -20, 0, 17), Text = command.Name,
                        FontFace = Uranium.Fonts.Medium, TextColor3 = Uranium.Theme.TextPrimary,
                        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 224, Parent = row,
                    })
                    local detail = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 23),
                        Size = UDim2.new(1, -20, 0, 16),
                        Text = command.Category .. (command.Description ~= "" and ("  ·  " .. command.Description) or ""),
                        FontFace = Uranium.Fonts.Regular, TextColor3 = Uranium.Theme.TextMuted,
                        TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 224, Parent = row,
                    })
                    Uranium:_BindTheme(name, "TextColor3", "TextPrimary")
                    Uranium:_BindTheme(detail, "TextColor3", "TextMuted")
                    row.MouseEnter:Connect(function() row.BackgroundTransparency = 0.12 end)
                    row.MouseLeave:Connect(function() row.BackgroundTransparency = 0.45 end)
                    row.MouseButton1Click:Connect(function()
                        object:Destroy()
                        Uranium:SafeCallback("Command:" .. command.Name, command.Callback, self)
                    end)
                    table.insert(object.Rows, row)
                end
            end
        end
        object.SearchConnection = search:GetPropertyChangedSignal("Text"):Connect(refresh)
        object.EscapeConnection = UserInputService.InputBegan:Connect(function(input)
            if input.KeyCode == Enum.KeyCode.Escape then object:Destroy() end
        end)
        refresh()
        self._CommandPalette = object
        search:CaptureFocus()
        return object
    end

    Track(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or Window._Unloaded then return end
        if input.KeyCode == Enum.KeyCode.K and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
            if Window._CommandPalette then Window:CloseCommandPalette() else Window:OpenCommandPalette() end
        end
    end))
    function Window:GetState(flag) return Uranium.StateManager:Get(flag) end
    function Window:SetState(flag, value) return Uranium.StateManager:Set(flag, value) end

    function Window:GetActiveModules()
        local active = {}
        local total = 0
        for _, m in ipairs(self._Modules) do
            total += 1
            if m.Toggle:GetValue() then
                table.insert(active, m.Name)
            end
        end
        return #active, total, active
    end

    function Window:_NotifyModulesChanged()
        local count, total, list = self:GetActiveModules()
        for _, listener in ipairs(self._ModuleListeners) do
            if type(listener) == "table" and listener.Connected then
                task.spawn(function()
                    if listener.Connected then Uranium:SafeCallback("ActiveModulesChanged", listener.Callback, count, total, list) end
                end)
            elseif type(listener) == "function" then
                task.spawn(function() Uranium:SafeCallback("ActiveModulesChanged", listener, count, total, list) end)
            end
        end
        self:_Emit("ActiveModulesChanged", count, total, list)
    end

    function Window:OnActiveModulesChanged(callback)
        if type(callback) ~= "function" then return nil end
        local listener = { Callback = callback, Connected = true }
        table.insert(self._ModuleListeners, listener)
        local count, total, list = self:GetActiveModules()
        task.spawn(function()
            if listener.Connected then Uranium:SafeCallback("ActiveModulesChanged", callback, count, total, list) end
        end)
        local connection = { Connected = true }
        function connection:Disconnect()
            if not self.Connected then return end
            self.Connected = false
            listener.Connected = false
        end
        return connection
    end

    function Window:DisableAllModules()
        local disabled = 0
        for _, m in ipairs(self._Modules) do
            if m.Toggle:GetValue() then
                m.Toggle:SetValue(false)
                disabled += 1
            end
        end
        return disabled
    end

    function Window:SetVisible(state)
        self:Toggle(state == true)
    end

    function Window:IsVisible()
        return isVisible
    end

    function Window:Toggle(forceState)
        if forceState ~= nil then
            isVisible = forceState
        else
            isVisible = not isVisible
        end

        AccountMenu.Visible = false
        CloseStatMenu()

        if isVisible then
            Window:_Emit("Opened", Window)
            MainFrame.Visible = true
            ApplyCursorState(true)
            TweenSpring(UIScale, 0.22, { Scale = responsiveScale })
            if Window._ActiveTab and Window._ActiveTab._SyncColumns then
                task.defer(Window._ActiveTab._SyncColumns)
            end
        else
            Window:_Emit("Closed", Window)
            ApplyCursorState(false)
            Tween(UIScale, 0.16, { Scale = responsiveScale * 0.94 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
            task.delay(0.16, function()
                if not isVisible and MainFrame then
                    MainFrame.Visible = false
                end
            end)
        end
    end

    function Window:Unload()
        if self._Unloaded then return end
        self._Unloaded = true
        self:_Emit("Unload", self)
        self:CloseCommandPalette()
        Uranium:DismissAllNotifications()
        if self._ContextMenu and self._ContextMenu.Destroy then self._ContextMenu:Destroy() end
        if self._ContextDismissConnection then self._ContextDismissConnection:Disconnect(); self._ContextDismissConnection = nil end
        for index = #self._PluginNames, 1, -1 do
            Uranium:UnregisterPlugin(self._PluginNames[index])
            self._PluginNames[index] = nil
        end
        for _, tab in ipairs(self._Tabs) do
            for _, section in ipairs(tab._Sections) do
                for index = #section._Items, 1, -1 do
                    local item = section._Items[index]
                    if item.Component and item.Component.Destroy then
                        pcall(function() item.Component:Destroy() end)
                    elseif item.Frame and item.Frame.Parent then
                        pcall(function() item.Frame:Destroy() end)
                    end
                end
            end
        end
        if self._Events then
            for _, signal in pairs(self._Events) do signal:Destroy() end
            table.clear(self._Events)
        end
        isVisible = false
        StopCursorLoop()
        ApplyCursorState(false)
        if MainFrame then
            MainFrame.Visible = false
        end
        CancelTweensUnder(ScreenGui)
        for _, conn in ipairs(Connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(Connections)
        if ScreenGui and ScreenGui.Parent then
            ScreenGui:Destroy()
        end
        if self._ConnectionManager then self._ConnectionManager:Destroy() end
        for flag, control in pairs(Uranium.StateManager.Controls) do
            if control and control._Window == self then
                Uranium.StateManager:Unregister(flag, control)
                if Uranium.Flags[flag] == control then Uranium.Flags[flag] = nil end
            end
        end
        table.clear(self._ModuleListeners)
        if GlobalEnv.__URANIUM_ACTIVE == Window then
            GlobalEnv.__URANIUM_ACTIVE = nil
        end
    end

    CreateTopIconButton("refresh-cw", 2, "Accent", function()
        SearchBox.Text = ""
        CloseStatMenu()
        Window:_NotifyModulesChanged()
        if Window._ActiveTab and Window._ActiveTab._SyncColumns then
            Window._ActiveTab._SyncColumns()
        end
        if config.OnRefresh then
            task.spawn(config.OnRefresh)
        end
        Uranium:Notify({
            Title = "Refreshed",
            Content = "Interface state synchronized.",
            Type = "Success",
            Duration = 2,
        })
    end)

    CreateTopIconButton("minus", 3, "TextPrimary", function()
        Window:Toggle(false)
        Uranium:Notify({
            Title = windowTitle .. " Minimized",
            Content = "Press " .. FormatKeyName(toggleKey) .. " to reopen.",
            Type = "Info",
            Duration = 3,
        })
    end)

    CreateTopIconButton("power", 4, "Negative", function()
        Window:Unload()
    end)

    Track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        local key = input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode or input.UserInputType
        if key == toggleKey then
            Window:Toggle()
            return
        end
        for _, kb in ipairs(Window._Keybinds) do
            if kb.Key == key then
                kb.OnPress()
            end
        end
    end))

    Track(UserInputService.InputEnded:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        local key = input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode or input.UserInputType
        for _, kb in ipairs(Window._Keybinds) do
            if kb.Key == key and kb.OnRelease then
                kb.OnRelease()
            end
        end
    end))

    SetSidebarCollapsed = function(state)
        sidebarCollapsed = state
        AccountMenu.Visible = false
        CloseStatMenu()
        local targetW = sidebarCollapsed and sidebarCollapsedW or sidebarExpandedW

        Tween(Sidebar, 0.24, { Size = UDim2.new(0, targetW, 1, -20) })
        Tween(Workspace, 0.24, {
            Position = UDim2.fromOffset(targetW + 22, 10),
            Size = UDim2.new(1, -(targetW + 32), 1, -20),
        })

        BrandTitle.Visible = not sidebarCollapsed
        BrandBadge.Visible = not sidebarCollapsed
        UserAccountHeading.Visible = not sidebarCollapsed
        UserInfoBox.Visible = not sidebarCollapsed
        UserMoreBtn.Visible = not sidebarCollapsed

        Tween(CollapseBtn, 0.22, {
            Position = sidebarCollapsed and UDim2.new(0.5, -13, 0.5, -13) or UDim2.new(1, -40, 0.5, -13),
        })
        Tween(AvatarFrame, 0.22, {
            Position = sidebarCollapsed and UDim2.new(0.5, -17, 0, 24) or UDim2.fromOffset(14, 32),
        })

        for _, cat in pairs(Window._Categories) do
            cat._HeaderLabel.Visible = not sidebarCollapsed
        end
        for _, tab in ipairs(Window._Tabs) do
            tab._Label.Visible = not sidebarCollapsed
        end
    end

    CollapseBtn.MouseButton1Click:Connect(function()
        SetSidebarCollapsed(not sidebarCollapsed)
    end)

    -- ========================================================================
    -- RESPONSIVE SCALING, VIEWPORT CLAMPING & MOBILE EDGE-SNAP
    -- ========================================================================
    local isTouchDevice = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

    ClampMainFrameToViewport = function(animated)
        if not ScreenGui or not MainFrame then return end
        local sgPos = ScreenGui.AbsolutePosition
        local sgSize = ScreenGui.AbsoluteSize
        if sgSize.X <= 0 or sgSize.Y <= 0 then return end

        local abs = MainFrame.AbsoluteSize
        local halfW = abs.X * 0.5
        local halfH = abs.Y * 0.5
        local pad = isTouchDevice and 10 or 20

        local minX = halfW + pad
        local maxX = sgSize.X - halfW - pad
        local minY = halfH + pad
        local maxY = sgSize.Y - halfH - pad

        local curX = (MainFrame.AbsolutePosition.X - sgPos.X) + halfW
        local curY = (MainFrame.AbsolutePosition.Y - sgPos.Y) + halfH

        local clampedX = (minX > maxX) and (sgSize.X * 0.5) or math.clamp(curX, minX, maxX)
        local clampedY = (minY > maxY) and (sgSize.Y * 0.5) or math.clamp(curY, minY, maxY)

        if math.abs(clampedX - curX) < 1 and math.abs(clampedY - curY) < 1 then
            return
        end

        local targetPos = UDim2.fromOffset(clampedX, clampedY)
        if animated then
            Tween(MainFrame, 0.2, { Position = targetPos })
        else
            MainFrame.Position = targetPos
        end
    end

    local function ComputeResponsiveScale()
        local cam = workspace.CurrentCamera
        if not cam then return 1 end
        local vp = cam.ViewportSize
        local baseW = defaultSize.X.Offset
        local baseH = defaultSize.Y.Offset
        local margin = isTouchDevice and 20 or 44
        local scaleX = (vp.X - margin) / math.max(baseW, 1)
        local scaleY = (vp.Y - margin) / math.max(baseH, 1)
        if not autoResponsive then return 1 end
        return math.clamp(math.min(scaleX, scaleY, responsiveMaxScale), responsiveMinScale, responsiveMaxScale)
    end

    local function UpdateResponsiveLayout(instant)
        responsiveScale = ComputeResponsiveScale()
        if isVisible then
            if instant then
                UIScale.Scale = responsiveScale * 0.94
                TweenSpring(UIScale, 0.25, { Scale = responsiveScale })
            else
                Tween(UIScale, 0.2, { Scale = responsiveScale })
            end
        end

        local cam = workspace.CurrentCamera
        if cam then
            local compact = autoResponsive and cam.ViewportSize.X < compactBreakpoint
            if compact ~= isCompactMode then
                isCompactMode = compact
                if compact and not sidebarCollapsed then
                    SetSidebarCollapsed(true)
                end
                for _, tabObj in ipairs(Window._Tabs) do
                    if tabObj._ApplyResponsiveColumns then
                        tabObj._ApplyResponsiveColumns(isCompactMode)
                    end
                end
            end
            task.defer(function()
                ClampMainFrameToViewport(not instant)
            end)
        end
    end

    UpdateResponsiveLayout(true)
    if workspace.CurrentCamera then
        Track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            UpdateResponsiveLayout(false)
        end))
    end

    local showFloatingToggle = (config.MobileToggle ~= false) and (isTouchDevice or config.AlwaysShowToggle == true)
    local btnSize = isTouchDevice and 48 or 42
    local MobileToggle = Create("TextButton", {
        Name = "MobileToggle",
        BackgroundColor3 = Uranium.Theme.CardBg,
        Position = UDim2.new(0, 14, 0.5, -btnSize / 2),
        Size = UDim2.fromOffset(btnSize, btnSize),
        Text = "",
        AutoButtonColor = false,
        Active = true,
        Visible = showFloatingToggle,
        ZIndex = 95,
        Parent = ScreenGui,
    })
    AddCorner(MobileToggle, 14)
    local MobileToggleStroke = AddStroke(MobileToggle, Uranium.Theme.Accent, 1.5, 0.15)
    Uranium:_BindTheme(MobileToggle, "BackgroundColor3", "CardBg")
    Uranium:_BindTheme(MobileToggleStroke, "Color", "Accent")

    local MobileIcon = Create("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(22, 22),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = 96,
        Parent = MobileToggle,
    })
    ApplyIcon(MobileIcon, config.LogoIcon or "radiation", Uranium.Theme.Accent)
    Uranium:_BindTheme(MobileIcon, "ImageColor3", "Accent")

    local function SnapMobileToggleToEdge()
        if not ScreenGui then return end
        local sgPos = ScreenGui.AbsolutePosition
        local sgSize = ScreenGui.AbsoluteSize
        if sgSize.X <= 0 or sgSize.Y <= 0 then return end

        local localX = MobileToggle.AbsolutePosition.X - sgPos.X
        local localY = MobileToggle.AbsolutePosition.Y - sgPos.Y
        local snapRight = (localX + btnSize * 0.5) > (sgSize.X * 0.5)
        local targetX = snapRight and (sgSize.X - btnSize - 14) or 14
        local targetY = math.clamp(localY, 44, math.max(44, sgSize.Y - btnSize - 24))
        Tween(MobileToggle, 0.22, { Position = UDim2.fromOffset(targetX, targetY) })
    end
    local mobDragging, mobMoved = false, false
    local mobDragStart, mobStartPos

    MobileToggle.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            mobDragging = true
            mobMoved = false
            mobDragStart = inp.Position
            mobStartPos = MobileToggle.Position
        end
    end)

    Track(UserInputService.InputChanged:Connect(function(inp)
        if mobDragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local delta = inp.Position - mobDragStart
            if delta.Magnitude > 8 then
                mobMoved = true
            end
            if mobMoved then
                MobileToggle.Position = UDim2.new(
                    mobStartPos.X.Scale,
                    mobStartPos.X.Offset + delta.X,
                    mobStartPos.Y.Scale,
                    mobStartPos.Y.Offset + delta.Y
                )
            end
        end
    end))

    Track(UserInputService.InputEnded:Connect(function(inp)
        if mobDragging and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
            mobDragging = false
            if mobMoved then
                SnapMobileToggleToEdge()
            else
                PulseClick(MobileToggle)
                Window:Toggle()
            end
        end
    end))

    -- ========================================================================
    -- TAB SWITCHING & GLOBAL SEARCH (Slide + Debounce)
    -- ========================================================================
    local function ApplyTabVisualState(t, isActive, instant)
        local dur = instant and 0 or 0.18
        if isActive then
            local pillCol = BlendColor(Uranium.Theme.Accent, Color3.fromRGB(255, 255, 255), 0.15)
            Tween(t._Button, dur, { BackgroundColor3 = Uranium.Theme.ActiveTabBg, BackgroundTransparency = 0 })
            Tween(t._Label, dur, { TextColor3 = Uranium.Theme.ActiveTabText })
            t._IconPill.BackgroundColor3 = pillCol
            Tween(t._IconPill, dur, { BackgroundTransparency = 0.2 })
            Tween(t._Icon, dur, { ImageColor3 = GetContrastColor(pillCol) })
            t._Label.FontFace = Uranium.Fonts.Bold
        else
            Tween(t._Button, dur, { BackgroundColor3 = Uranium.Theme.ElementBg, BackgroundTransparency = 1 })
            Tween(t._Label, dur, { TextColor3 = Uranium.Theme.TextSecondary })
            Tween(t._IconPill, dur, { BackgroundTransparency = 1 })
            Tween(t._Icon, dur, { ImageColor3 = Uranium.Theme.TextMuted })
            t._Label.FontFace = Uranium.Fonts.Medium
        end
    end

    local ApplySearchFilter

    local function FilterSingleTab(tabObj, query)
        if query == "" then
            for _, sec in ipairs(tabObj._Sections) do
                sec._Card.Visible = sec._ManualVisible ~= false
                for _, item in ipairs(sec._Items) do
                    item.Frame.Visible = item.ManualVisible ~= false
                end
            end
            for _, statRow in ipairs(tabObj._StatRows) do
                statRow.Visible = true
            end
            if tabObj._SyncColumns then
                task.defer(tabObj._SyncColumns)
            end
            return true
        end

        local tabMatched = false
        for _, sec in ipairs(tabObj._Sections) do
            local secHeaderText = string.lower((sec._Title or "") .. " " .. (sec._Subtitle or ""))
            local secTitleMatch = string.find(secHeaderText, query, 1, true) ~= nil
            local anyItemMatch = false
            for _, item in ipairs(sec._Items) do
                local match = secTitleMatch or (string.find(item.SearchText, query, 1, true) ~= nil)
                local visible = item.ManualVisible ~= false and match
                item.Frame.Visible = visible
                if visible then anyItemMatch = true end
            end
            sec._Card.Visible = sec._ManualVisible ~= false and anyItemMatch
            if anyItemMatch then
                tabMatched = true
            end
        end

        if not tabMatched then
            local tabText = string.lower((tabObj._Name or "") .. " " .. (tabObj._PageTitle or ""))
            if string.find(tabText, query, 1, true) ~= nil then
                tabMatched = true
                for _, sec in ipairs(tabObj._Sections) do
                    sec._Card.Visible = sec._ManualVisible ~= false
                    for _, item in ipairs(sec._Items) do
                        item.Frame.Visible = item.ManualVisible ~= false
                    end
                end
            end
        end

        for _, statRow in ipairs(tabObj._StatRows) do
            statRow.Visible = false
        end

        if tabObj._SyncColumns then
            task.defer(tabObj._SyncColumns)
        end

        return tabMatched
    end

    local function SelectTab(tabObj, skipFilter)
        if Window._ActiveTab == tabObj then return end
        CloseStatMenu()
        for _, t in ipairs(Window._Tabs) do
            local isTarget = (t == tabObj)
            t._Page.Visible = isTarget
            ApplyTabVisualState(t, isTarget, false)
        end
        local previousTab = Window._ActiveTab
        Window._ActiveTab = tabObj
        PageTitle.Text = tabObj._PageTitle
        Window:_Emit("TabChanged", tabObj, previousTab)

        tabObj._Page.Position = UDim2.fromOffset(0, 8)
        Tween(tabObj._Page, 0.2, { Position = UDim2.fromOffset(0, 0) })

        if not skipFilter and ApplySearchFilter then
            ApplySearchFilter(true)
        end
        if tabObj._SyncColumns then
            tabObj._SyncColumns()
            task.defer(tabObj._SyncColumns)
        end
    end

    ApplySearchFilter = function(skipAutoSwitch)
        local rawText = SearchBox.Text or ""
        local query = string.lower(rawText:gsub("^%s+", ""):gsub("%s+$", ""))
        ClearSearchBtn.Visible = rawText ~= ""

        local active = Window._ActiveTab
        local activeHasMatch = false
        local firstMatchingTab = nil
        local matchMap = {}

        for _, tabObj in ipairs(Window._Tabs) do
            local matched = FilterSingleTab(tabObj, query)
            matchMap[tabObj] = matched
            if matched then
                if not firstMatchingTab then
                    firstMatchingTab = tabObj
                end
                if tabObj == active then
                    activeHasMatch = true
                end
            end
        end

        if not skipAutoSwitch and query ~= "" and not activeHasMatch and firstMatchingTab then
            SelectTab(firstMatchingTab, true)
            active = Window._ActiveTab
        end

        for _, tabObj in ipairs(Window._Tabs) do
            if tabObj == active then
                tabObj._Label.TextTransparency = 0
                tabObj._Icon.ImageTransparency = 0
            else
                local dimAlpha = (query ~= "" and not matchMap[tabObj]) and 0.65 or 0
                tabObj._Label.TextTransparency = dimAlpha
                tabObj._Icon.ImageTransparency = dimAlpha
            end
        end
    end

    SearchBox.Focused:Connect(function()
        Tween(SearchStroke, 0.15, { Color = Uranium.Theme.Accent })
        Tween(SearchIcon, 0.15, { ImageColor3 = Uranium.Theme.Accent })
    end)
    SearchBox.FocusLost:Connect(function()
        Tween(SearchStroke, 0.15, { Color = Uranium.Theme.CardStroke })
        Tween(SearchIcon, 0.15, { ImageColor3 = Uranium.Theme.TextMuted })
    end)

    local searchDebounceId = 0
    SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        searchDebounceId += 1
        local myId = searchDebounceId
        ClearSearchBtn.Visible = (SearchBox.Text or "") ~= ""
        task.delay(0.06, function()
            if myId == searchDebounceId and not Window._Unloaded then
                ApplySearchFilter(false)
            end
        end)
    end)

    ClearSearchBtn.MouseButton1Click:Connect(function()
        SearchBox.Text = ""
    end)

    Uranium:_BindThemeCallback(Sidebar, function()
        for _, t in ipairs(Window._Tabs) do
            ApplyTabVisualState(t, Window._ActiveTab == t, true)
        end
    end)
    
    -- ========================================================================
    -- CATEGORY & TAB CREATION API
    -- ========================================================================
    local function CreateTabInternal(categoryObj, tabConfig)
        tabConfig = tabConfig or {}
        local tabName = tabConfig.Name or "Tab"
        local tabTitle = tabConfig.Title or tabName
        local tabIcon = tabConfig.Icon or "layout-dashboard"

        local tabBtn = Create("TextButton", {
            Name = "Tab_" .. tabName,
            BackgroundColor3 = Uranium.Theme.ElementBg,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 38),
            Text = "",
            AutoButtonColor = false,
            ZIndex = 7,
            Parent = categoryObj._TabsHolder,
        })
        AddCorner(tabBtn, 10)

        local iconPill = Create("Frame", {
            Name = "IconPill",
            BackgroundColor3 = BlendColor(Uranium.Theme.Accent, Color3.fromRGB(255, 255, 255), 0.15),
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(9, 7),
            Size = UDim2.fromOffset(24, 24),
            ZIndex = 8,
            Parent = tabBtn,
        })
        AddCorner(iconPill, 7)

        local iconImg = Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(15, 15),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            ZIndex = 9,
            Parent = iconPill,
        })
        ApplyIcon(iconImg, tabIcon, Uranium.Theme.TextMuted)

        local label = Create("TextLabel", {
            Name = "TabLabel",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(42, 0),
            Size = UDim2.new(1, -50, 1, 0),
            FontFace = Uranium.Fonts.Medium,
            Text = tabName,
            TextColor3 = Uranium.Theme.TextSecondary,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Visible = not sidebarCollapsed,
            ZIndex = 8,
            Parent = tabBtn,
        })

        local Page = Create("ScrollingFrame", {
            Name = "Page_" .. tabName,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Color3.fromRGB(68, 74, 68),
            Active = true,
            Visible = false,
            ZIndex = 5,
            Parent = PagesHolder,
        }, {
            Create("UIPadding", {
                PaddingTop = UDim.new(0, 2),
                PaddingBottom = UDim.new(0, 14),
                PaddingLeft = UDim.new(0, 2),
                PaddingRight = UDim.new(0, 8),
            }),
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                Padding = UDim.new(0, 12),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        local ColumnsWrap = Create("Frame", {
            Name = "ColumnsWrap",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            LayoutOrder = 20,
            Visible = false,
            ZIndex = 5,
            Parent = Page,
        })

        local LeftCol = Create("Frame", {
            Name = "LeftColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0.5, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 5,
            Parent = ColumnsWrap,
        })
        local LeftLayout = Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 12),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = LeftCol,
        })

        local RightCol = Create("Frame", {
            Name = "RightColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0.5, 6, 0, 0),
            Size = UDim2.new(0.5, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 5,
            Parent = ColumnsWrap,
        })
        local RightLayout = Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            Padding = UDim.new(0, 12),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = RightCol,
        })

        local function SyncColumnsHeight()
            if isCompactMode then
                local lh = LeftLayout.AbsoluteContentSize.Y
                local rh = RightLayout.AbsoluteContentSize.Y
                local gap = (lh > 0 and rh > 0) and 12 or 0
                RightCol.Position = UDim2.fromOffset(0, lh + gap)
                ColumnsWrap.Size = UDim2.new(1, 0, 0, lh + gap + rh)
            else
                RightCol.Position = UDim2.new(0.5, 6, 0, 0)
                local h = math.max(LeftLayout.AbsoluteContentSize.Y, RightLayout.AbsoluteContentSize.Y)
                ColumnsWrap.Size = UDim2.new(1, 0, 0, h)
            end
        end

        local function ApplyResponsiveColumns(compact)
            if compact then
                LeftCol.Size = UDim2.new(1, 0, 0, 0)
                RightCol.Size = UDim2.new(1, 0, 0, 0)
            else
                LeftCol.Size = UDim2.new(0.5, -6, 0, 0)
                RightCol.Size = UDim2.new(0.5, -6, 0, 0)
            end
            SyncColumnsHeight()
        end

        ApplyResponsiveColumns(isCompactMode)
        LeftLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(SyncColumnsHeight)
        RightLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(SyncColumnsHeight)

        local Tab = {
            _Frame = tabBtn,
            _Name = tabName,
            _Category = categoryObj,
            _Button = tabBtn,
            _Label = label,
            _Icon = iconImg,
            _IconPill = iconPill,
            _Page = Page,
            _PageTitle = tabTitle,
            _Sections = {},
            _StatRows = {},
            _LeftCount = 0,
            _RightCount = 0,
            _FullOrder = 30,
            _SyncColumns = SyncColumnsHeight,
            _ApplyResponsiveColumns = ApplyResponsiveColumns,
        }

        tabBtn.MouseEnter:Connect(function()
            if Window._ActiveTab ~= Tab then
                Tween(tabBtn, 0.14, { BackgroundTransparency = 0.45 })
                Tween(label, 0.14, { TextColor3 = Uranium.Theme.TextPrimary })
            end
        end)
        tabBtn.MouseLeave:Connect(function()
            if Window._ActiveTab ~= Tab then
                Tween(tabBtn, 0.14, { BackgroundTransparency = 1 })
                Tween(label, 0.14, { TextColor3 = Uranium.Theme.TextSecondary })
            end
        end)
        tabBtn.MouseButton1Click:Connect(function()
            SelectTab(Tab)
        end)

        -- ====================================================================
        -- KPI / STAT ROW
        -- ====================================================================
        function Tab:AddStatRow()
            local rowFrame = Create("Frame", {
                Name = "StatRow",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 136),
                LayoutOrder = 10 + #Tab._StatRows,
                ZIndex = 5,
                Parent = Page,
            }, {
                Create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    Padding = UDim.new(0, 12),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }),
            })
            table.insert(Tab._StatRows, rowFrame)

            local cards = {}
            local StatRow = {}

            local function ReflowCards()
                local count = #cards
                if count == 0 then return end
                local totalGap = 12 * (count - 1)
                for _, c in ipairs(cards) do
                    c.Size = UDim2.new(1 / count, -(totalGap / count), 1, 0)
                end
            end

            function StatRow:AddStat(sConfig)
                sConfig = sConfig or {}
                local isGlow = sConfig.Glow == true
                local menuItems = sConfig.Menu

                local card = Create("Frame", {
                    Name = "StatCard",
                    BackgroundColor3 = Uranium.Theme.CardBg,
                    Size = UDim2.new(1, 0, 1, 0),
                    Active = true,
                    ClipsDescendants = true,
                    ZIndex = 6,
                    Parent = rowFrame,
                })
                AddCorner(card, 14)
                local stroke = AddStroke(card, Uranium.Theme.CardStroke, 1)
                Uranium:_BindTheme(card, "BackgroundColor3", "CardBg")

                local glowCtrl = AddCardGlow(card, stroke, 14, isGlow)

                local content = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 7,
                    Parent = card,
                }, {
                    Create("UIPadding", {
                        PaddingTop = UDim.new(0, 14),
                        PaddingBottom = UDim.new(0, 14),
                        PaddingLeft = UDim.new(0, 16),
                        PaddingRight = UDim.new(0, 16),
                    }),
                })

                local iconBox = Create("Frame", {
                    BackgroundColor3 = isGlow and Uranium.Theme.AccentDark or Uranium.Theme.ElementBg,
                    Size = UDim2.fromOffset(32, 32),
                    ZIndex = 8,
                    Parent = content,
                })
                AddCorner(iconBox, 9)
                local iconStroke = AddStroke(iconBox, isGlow and BlendColor(Uranium.Theme.Accent, Uranium.Theme.ElementStroke, 0.4) or Uranium.Theme.ElementStroke, 1)

                local sIcon = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(16, 16),
                    Position = UDim2.fromScale(0.5, 0.5),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    ZIndex = 9,
                    Parent = iconBox,
                })
                ApplyIcon(sIcon, sConfig.Icon or "activity", isGlow and BlendColor(Uranium.Theme.Accent, Color3.fromRGB(255, 255, 255), 0.35) or Uranium.Theme.TextSecondary)

                local function SyncIconColors(T)
                    T = T or Uranium.Theme
                    if isGlow then
                        iconBox.BackgroundColor3 = T.AccentDark
                        iconStroke.Color = BlendColor(T.Accent, T.ElementStroke, 0.4)
                        sIcon.ImageColor3 = BlendColor(T.Accent, Color3.fromRGB(255, 255, 255), 0.35)
                    else
                        iconBox.BackgroundColor3 = T.ElementBg
                        iconStroke.Color = T.ElementStroke
                        sIcon.ImageColor3 = T.TextSecondary
                    end
                end
                Uranium:_BindThemeCallback(iconBox, SyncIconColors)

                local function HasMenu()
                    return type(menuItems) == "function" or (type(menuItems) == "table" and #menuItems > 0)
                end

                local dotsBtn = Create("TextButton", {
                    Name = "MenuButton",
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -24, 0, 2),
                    Size = UDim2.fromOffset(26, 26),
                    Text = "",
                    AutoButtonColor = false,
                    Visible = HasMenu(),
                    ZIndex = 9,
                    Parent = content,
                })
                AddCorner(dotsBtn, 7)

                local dotsIcon = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(14, 14),
                    Position = UDim2.fromScale(0.5, 0.5),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    ZIndex = 10,
                    Parent = dotsBtn,
                })
                ApplyIcon(dotsIcon, "more-vertical", Uranium.Theme.TextMuted)

                local dotsTween = nil
                dotsBtn.MouseEnter:Connect(function()
                    if dotsTween then dotsTween:Cancel() end
                    dotsTween = Tween(dotsBtn, 0.12, { BackgroundTransparency = 0.4 })
                    Tween(dotsIcon, 0.12, { ImageColor3 = Uranium.Theme.TextPrimary })
                end)
                dotsBtn.MouseLeave:Connect(function()
                    if dotsTween then dotsTween:Cancel() end
                    dotsTween = Tween(dotsBtn, 0.12, { BackgroundTransparency = 1 })
                    Tween(dotsIcon, 0.12, { ImageColor3 = Uranium.Theme.TextMuted })
                end)
                dotsBtn.MouseButton1Down:Connect(function()
                    OpenStatMenu(dotsBtn, menuItems)
                end)

                local titleLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 44),
                    Size = UDim2.new(1, 0, 0, 16),
                    FontFace = Uranium.Fonts.Medium,
                    Text = sConfig.Title or "Metric",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 8,
                    Parent = content,
                })
                Uranium:_BindTheme(titleLbl, "TextColor3", "TextSecondary")

                local valRow = Create("Frame", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 62),
                    Size = UDim2.new(1, 0, 0, 28),
                    ZIndex = 8,
                    Parent = content,
                }, {
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        Padding = UDim.new(0, 8),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })

                local valLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = tostring(sConfig.Value or "0"),
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 24,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    LayoutOrder = 1,
                    ZIndex = 8,
                    Parent = valRow,
                })
                Uranium:_BindTheme(valLbl, "TextColor3", "TextPrimary")

                local currentBadgeType = sConfig.BadgeType or "Positive"
                local function ResolveBadgeColor(bType)
                    if bType == "Negative" or bType == "Error" then
                        return Uranium.Theme.Negative
                    elseif bType == "Warning" then
                        return Uranium.Theme.Warning
                    end
                    return Uranium.Theme.Accent
                end

                local badgeLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 0, 16),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = sConfig.Badge or "",
                    TextColor3 = ResolveBadgeColor(currentBadgeType),
                    TextSize = 11,
                    Visible = (sConfig.Badge ~= nil and sConfig.Badge ~= ""),
                    LayoutOrder = 2,
                    ZIndex = 8,
                    Parent = valRow,
                })
                Uranium:_BindThemeCallback(badgeLbl, function()
                    badgeLbl.TextColor3 = ResolveBadgeColor(currentBadgeType)
                end)

                local subLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 93),
                    Size = UDim2.new(1, 0, 0, 15),
                    FontFace = Uranium.Fonts.Regular,
                    Text = sConfig.Subtext or "",
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 8,
                    Parent = content,
                })
                Uranium:_BindTheme(subLbl, "TextColor3", "TextMuted")

                table.insert(cards, card)
                ReflowCards()

                local StatObj = {}
                function StatObj:SetTitle(text)
                    titleLbl.Text = tostring(text or "")
                end
                function StatObj:SetValue(val)
                    valLbl.Text = tostring(val)
                end
                function StatObj:SetBadge(text, badgeType)
                    badgeLbl.Text = text or ""
                    badgeLbl.Visible = (text ~= nil and text ~= "")
                    if badgeType then
                        currentBadgeType = badgeType
                        badgeLbl.TextColor3 = ResolveBadgeColor(badgeType)
                    end
                end
                function StatObj:SetSubtext(text)
                    subLbl.Text = text or ""
                end
                function StatObj:SetIcon(iconName)
                    ApplyIcon(sIcon, iconName, sIcon.ImageColor3)
                end
                function StatObj:SetGlow(state)
                    isGlow = state == true
                    glowCtrl:SetEnabled(isGlow)
                    SyncIconColors(Uranium.Theme)
                end
                function StatObj:GetGlow()
                    return isGlow
                end
                function StatObj:SetMenu(newItems)
                    menuItems = newItems
                    dotsBtn.Visible = HasMenu()
                end
                return StatObj
            end

            function StatRow:AddActiveModulesStat(sConfig)
                sConfig = sConfig or {}
                local stat = StatRow:AddStat({
                    Title = sConfig.Title or "Active Modules",
                    Value = "0",
                    Badge = "0/0",
                    BadgeType = "Accent",
                    Subtext = "No modules active",
                    Icon = sConfig.Icon or "cpu",
                    Glow = sConfig.Glow ~= false,
                    Menu = sConfig.Menu,
                })

                Window:OnActiveModulesChanged(function(count, total, names)
                    stat:SetValue(tostring(count))
                    stat:SetBadge(
                        count > 0 and (tostring(count) .. "/" .. tostring(total) .. " Live") or "Idle",
                        count > 0 and "Accent" or "Warning"
                    )
                    if count == 0 then
                        stat:SetSubtext("No modules enabled")
                    elseif count <= 2 then
                        stat:SetSubtext(table.concat(names, ", "))
                    else
                        stat:SetSubtext(string.format("%s, %s +%d more", names[1], names[2], count - 2))
                    end
                end)

                return stat
            end

            return StatRow
        end

        -- ====================================================================
        -- BENTO SECTION CARDS (Left / Right / Full)
        -- ====================================================================
        function Tab:AddSection(secConfig)
            secConfig = secConfig or {}
            local secTitle = secConfig.Title or "Section"
            local secSub = secConfig.Subtitle
            local side = secConfig.Side

            local parentCol
            if side == "Full" then
                parentCol = Page
            else
                ColumnsWrap.Visible = true
                if side == "Left" then
                    parentCol = LeftCol
                    Tab._LeftCount += 1
                elseif side == "Right" then
                    parentCol = RightCol
                    Tab._RightCount += 1
                else
                    if Tab._LeftCount <= Tab._RightCount then
                        parentCol = LeftCol
                        Tab._LeftCount += 1
                    else
                        parentCol = RightCol
                        Tab._RightCount += 1
                    end
                end
            end

            local card = Create("Frame", {
                Name = "Section_" .. secTitle,
                BackgroundColor3 = Uranium.Theme.CardBg,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Active = true,
                ClipsDescendants = true,
                LayoutOrder = (side == "Full") and Tab._FullOrder or (#Tab._Sections + 1),
                ZIndex = 6,
                Parent = parentCol,
            })
            if side == "Full" then
                Tab._FullOrder += 1
            end

            AddCorner(card, 14)
            local stroke = AddStroke(card, Uranium.Theme.CardStroke, 1)
            Uranium:_BindTheme(card, "BackgroundColor3", "CardBg")

            if secConfig.Glow then
                AddCardGlow(card, stroke, 14, true)
            else
                Uranium:_BindTheme(stroke, "Color", "CardStroke")
            end

            local body = Create("Frame", {
                Name = "Body",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                ZIndex = 7,
                Parent = card,
            }, {
                Create("UIPadding", {
                    PaddingTop = UDim.new(0, 14),
                    PaddingBottom = UDim.new(0, 14),
                    PaddingLeft = UDim.new(0, 16),
                    PaddingRight = UDim.new(0, 16),
                }),
                Create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Vertical,
                    Padding = UDim.new(0, 10),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }),
            })

            local headerRow = Create("Frame", {
                Name = "Header",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, secSub and 36 or 28),
                LayoutOrder = 0,
                ZIndex = 8,
                Parent = body,
            })

            local textOffsetX = 0
            if secConfig.Icon then
                local badge = Create("Frame", {
                    BackgroundColor3 = secConfig.Glow and Uranium.Theme.AccentDark or Uranium.Theme.ElementBg,
                    Size = UDim2.fromOffset(28, 28),
                    Position = UDim2.new(0, 0, 0.5, -14),
                    ZIndex = 8,
                    Parent = headerRow,
                })
                AddCorner(badge, 8)
                local bStroke = AddStroke(badge, secConfig.Glow and BlendColor(Uranium.Theme.Accent, Uranium.Theme.ElementStroke, 0.4) or Uranium.Theme.ElementStroke, 1)

                local img = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(15, 15),
                    Position = UDim2.fromScale(0.5, 0.5),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    ZIndex = 9,
                    Parent = badge,
                })
                ApplyIcon(img, secConfig.Icon, secConfig.Glow and Uranium.Theme.Accent or Uranium.Theme.TextSecondary)

                Uranium:_BindThemeCallback(badge, function(T)
                    if secConfig.Glow then
                        badge.BackgroundColor3 = T.AccentDark
                        bStroke.Color = BlendColor(T.Accent, T.ElementStroke, 0.4)
                        img.ImageColor3 = T.Accent
                    else
                        badge.BackgroundColor3 = T.ElementBg
                        bStroke.Color = T.ElementStroke
                        img.ImageColor3 = T.TextSecondary
                    end
                end)
                textOffsetX = 38
            end

            local secTitleLbl = Create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(textOffsetX, secSub and 0 or 4),
                Size = UDim2.new(1, -textOffsetX, 0, 18),
                FontFace = Uranium.Fonts.Bold,
                Text = secTitle,
                TextColor3 = Uranium.Theme.TextPrimary,
                TextSize = 15,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 8,
                Parent = headerRow,
            })
            Uranium:_BindTheme(secTitleLbl, "TextColor3", "TextPrimary")

            if secSub then
                local secSubLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(textOffsetX, 19),
                    Size = UDim2.new(1, -textOffsetX, 0, 15),
                    FontFace = Uranium.Fonts.Regular,
                    Text = secSub,
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 8,
                    Parent = headerRow,
                })
                Uranium:_BindTheme(secSubLbl, "TextColor3", "TextMuted")
            end

            local sep = Create("Frame", {
                BackgroundColor3 = Uranium.Theme.CardStroke,
                BackgroundTransparency = 0.45,
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 1),
                LayoutOrder = 1,
                ZIndex = 8,
                Parent = body,
            })
            Uranium:_BindTheme(sep, "BackgroundColor3", "CardStroke")

            local Section = {
                _Card = card,
                _Body = body,
                _Title = secTitle,
                _TitleLabel = secTitleLbl,
                _Subtitle = secSub or "",
                _Items = {},
                _Order = 10,
            }
            local AttachNestedBuilders
            table.insert(Tab._Sections, Section)
            function Section:SetVisible(state)
                self._ManualVisible = state == true
                if self._Card then self._Card.Visible = state == true end
                Window:_Emit("SectionVisibilityChanged", self, state == true)
                task.defer(SyncColumnsHeight)
            end
            function Section:SetTitle(text)
                self._Title = tostring(text or "")
                if self._TitleLabel then self._TitleLabel.Text = self._Title end
            end
            function Section:Destroy()
                for index = #self._Items, 1, -1 do
                    local item = self._Items[index]
                    if item.Component and item.Component.Destroy then item.Component:Destroy()
                    elseif item.Frame and item.Frame.Parent then item.Frame:Destroy() end
                end
                if self._Card and self._Card.Parent then self._Card:Destroy() end
                Window:_Emit("SectionRemoved", self)
                for index = #Tab._Sections, 1, -1 do
                    if Tab._Sections[index] == self then table.remove(Tab._Sections, index) break end
                end
                task.defer(SyncColumnsHeight)
            end
            task.defer(SyncColumnsHeight)

            local function RegisterItem(frame, searchText, component, componentConfig)
                Section._Order += 1
                frame.LayoutOrder = Section._Order
                local item = { Frame = frame, SearchText = string.lower(searchText or ""), Component = component, Destroyed = false, ManualVisible = true }
                table.insert(Section._Items, item)

                if component and type(component) == "table" then
                    local cfg = componentConfig or {}
                    local cfgFlag = cfg.Flag
                    component._Frame, component._Section, component._Window = frame, Section, Window
                    component._Destroyed = false
                    component._Connections = component._Connections or CreateConnectionManager()
                    component._Events = component._Events or {}
                    component._Events.Changed = component._Events.Changed or CreateSignal("Control.Changed")
                    component._Events.Destroyed = component._Events.Destroyed or CreateSignal("Control.Destroyed")

                    function component:OnChanged(callback) return self._Events.Changed:Connect(callback) end
                    function component:OnDestroy(callback) return self._Events.Destroyed:Connect(callback) end
                    function component:NotifyChanged(value, previous)
                        if self._Destroyed then return end
                        self._Events.Changed:Fire(value, previous)
                        if cfgFlag then Uranium.StateManager:Sync(cfgFlag, value, self) end
                        self._Window:_Emit("ControlChanged", self, value, previous)
                    end
                    function component:SetVisible(state)
                        if self._Destroyed or not self._Frame then return false end
                        self._ManualVisible = state == true
                        item.ManualVisible = self._ManualVisible
                        local dependencyVisible = not (
                            self._DependencyOptions
                            and self._DependencyOptions.Mode ~= "Disable"
                            and self._DependencySatisfied == false
                        )
                        self._Frame.Visible = self._ManualVisible and dependencyVisible
                        task.defer(SyncColumnsHeight)
                        return true
                    end
                    function component:GetVisible() return not self._Destroyed and self._Frame ~= nil and self._Frame.Visible end
                    function component:SetDisabled(state, inherited)
                        if self._Destroyed or not self._Frame then return false end
                        if inherited == true then
                            self._ParentDisabled = state == true
                        else
                            self._ManualDisabled = state == true
                        end
                        local dependencyDisabled = self._DependencyOptions
                            and self._DependencyOptions.Mode == "Disable"
                            and self._DependencySatisfied == false
                        self.Disabled = self._ManualDisabled == true
                            or self._ParentDisabled == true
                            or dependencyDisabled == true
                        for _, node in ipairs(self._Frame:GetDescendants()) do
                            if node:IsA("GuiButton") or node:IsA("TextBox") then
                                node.Active = not self.Disabled
                                node.Selectable = not self.Disabled
                                if node:IsA("GuiButton") then node.AutoButtonColor = not self.Disabled end
                            end
                        end
                        if self._Frame:IsA("GuiButton") or self._Frame:IsA("TextBox") then
                            self._Frame.Active = not self.Disabled
                            self._Frame.Selectable = not self.Disabled
                        end
                        self._Frame:SetAttribute("UraniumDisabled", self.Disabled)
                        return true
                    end
                    function component:GetDisabled() return self.Disabled == true end
                    function component:SetTitle(text)
                        if self._Destroyed then return false end
                        if self._TitleLabel and self._TitleLabel.Parent then self._TitleLabel.Text = tostring(text or "") end
                        self.Title = tostring(text or "")
                        return self._TitleLabel ~= nil
                    end
                    function component:SetDescription(text)
                        if self._Destroyed then return false end
                        if self._DescriptionLabel and self._DescriptionLabel.Parent then self._DescriptionLabel.Text = tostring(text or "") end
                        self.Description = tostring(text or "")
                        return self._DescriptionLabel ~= nil
                    end
                    function component:SetTooltip(text, options)
                        if self._Destroyed or not self._Frame then return false end
                        local tooltipConfig = type(text) == "table" and text or (options or {})
                        self._TooltipText = tostring(type(text) == "table" and (text.Text or text.Description or "") or text or "")
                        if self._TooltipFrame and self._TooltipFrame.Parent then self._TooltipFrame:Destroy() end
                        self._TooltipFrame = nil
                        self._TooltipGeneration = (self._TooltipGeneration or 0) + 1
                        if self._TooltipText == "" then return true end
                        local tooltipDelay = math.max(0, tonumber(tooltipConfig.Delay) or 0.25)
                        local tooltipDuration = math.max(0, tonumber(tooltipConfig.Duration) or 0)
                        local tooltipPosition = tostring(tooltipConfig.Position or "Top")
                        local followCursor = tooltipConfig.FollowCursor == true or tooltipPosition == "Cursor"
                        if tooltipPosition == "Cursor" then tooltipPosition = "Top" end
                        if tooltipPosition ~= "Top" and tooltipPosition ~= "Bottom"
                            and tooltipPosition ~= "Left" and tooltipPosition ~= "Right" then
                            tooltipPosition = "Top"
                        end

                        local tip = Create("Frame", {
                            Name = "UraniumTooltip", BackgroundColor3 = Uranium.Theme.CardBg,
                            BackgroundTransparency = 0.02, Size = UDim2.fromOffset(180, 34),
                            Visible = false, Active = false, Selectable = false,
                            ZIndex = 200, Parent = ScreenGui,
                        })
                        AddCorner(tip, 8)
                        local tipStroke = AddStroke(tip, Uranium.Theme.CardStroke, 1)
                        Uranium:_BindTheme(tip, "BackgroundColor3", "CardBg")
                        Uranium:_BindTheme(tipStroke, "Color", "CardStroke")
                        local tipLabel = Create("TextLabel", {
                            BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 3),
                            Size = UDim2.new(1, -18, 1, -6), FontFace = Uranium.Fonts.Regular,
                            Text = self._TooltipText, TextColor3 = Uranium.Theme.TextPrimary,
                            TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                            ZIndex = 201, Parent = tip,
                        })
                        Uranium:_BindTheme(tipLabel, "TextColor3", "TextPrimary")
                        self._TooltipFrame = tip
                        local target = self._Frame
                        local cursorConnection = nil
                        local hovered = false

                        local function getWindowBounds()
                            local windowPosition = MainFrame.AbsolutePosition
                            local windowSize = MainFrame.AbsoluteSize
                            local margin = 8
                            local minX = windowPosition.X + margin
                            local minY = windowPosition.Y + margin
                            local maxX = math.max(minX, windowPosition.X + windowSize.X - tip.AbsoluteSize.X - margin)
                            local maxY = math.max(minY, windowPosition.Y + windowSize.Y - tip.AbsoluteSize.Y - margin)
                            return minX, minY, maxX, maxY
                        end

                        local function updateCursorPosition()
                            if self._Destroyed or not tip.Parent or not tip.Visible then return end
                            local minX, minY, maxX, maxY = getWindowBounds()
                            local mouse = UserInputService:GetMouseLocation()
                            local tipSize = tip.AbsoluteSize
                            local gap = 16
                            local x = mouse.X + gap
                            local y = mouse.Y + gap

                            -- Prefer below/right of the pointer, then flip when
                            -- the tooltip would leave the Uranium window.
                            if x > maxX then x = mouse.X - tipSize.X - gap end
                            if y > maxY then y = mouse.Y - tipSize.Y - gap end

                            tip.Position = UDim2.fromOffset(
                                math.clamp(x, minX, maxX),
                                math.clamp(y, minY, maxY)
                            )
                        end

                        local function disconnectCursor()
                            if cursorConnection then
                                if self._Connections then
                                    self._Connections:Remove(cursorConnection, false)
                                end
                                pcall(function() cursorConnection:Disconnect() end)
                                cursorConnection = nil
                            end
                        end

                        local function hide()
                            hovered = false
                            self._TooltipGeneration += 1
                            disconnectCursor()
                            tip.Visible = false
                        end

                        local function show()
                            if hovered then return end
                            hovered = true
                            local generation = self._TooltipGeneration
                            task.delay(tooltipDelay, function()
                                if self._Destroyed or not target.Parent
                                    or generation ~= self._TooltipGeneration or not hovered then
                                    return
                                end

                                if followCursor then
                                    tip.Visible = true
                                    updateCursorPosition()
                                    disconnectCursor()
                                    cursorConnection = RunService.RenderStepped:Connect(updateCursorPosition)
                                    if self._Connections then self._Connections:Add(cursorConnection) end
                                else
                                    local targetPosition = target.AbsolutePosition
                                    local targetSize = target.AbsoluteSize
                                    local tooltipSize = tip.AbsoluteSize
                                    local minX, minY, maxX, maxY = getWindowBounds()

                                    local function getPosition(side)
                                        local x = targetPosition.X + (targetSize.X - tooltipSize.X) / 2
                                        local y = targetPosition.Y - tooltipSize.Y - 7
                                        if side == "Bottom" then
                                            y = targetPosition.Y + targetSize.Y + 7
                                        elseif side == "Left" then
                                            x = targetPosition.X - tooltipSize.X - 7
                                            y = targetPosition.Y + (targetSize.Y - tooltipSize.Y) / 2
                                        elseif side == "Right" then
                                            x = targetPosition.X + targetSize.X + 7
                                            y = targetPosition.Y + (targetSize.Y - tooltipSize.Y) / 2
                                        end
                                        return x, y
                                    end

                                    local opposite = { Top = "Bottom", Bottom = "Top", Left = "Right", Right = "Left" }
                                    local sides = { tooltipPosition, opposite[tooltipPosition], "Top", "Bottom", "Left", "Right" }
                                    local tried, x, y, placed = {}, nil, nil, false

                                    for _, side in ipairs(sides) do
                                        if side and not tried[side] then
                                            tried[side] = true
                                            local candidateX, candidateY = getPosition(side)
                                            if candidateY >= minY and candidateY <= maxY then
                                                x = math.clamp(candidateX, minX, maxX)
                                                y = candidateY
                                                placed = true
                                                break
                                            end
                                        end
                                    end

                                    if not placed then
                                        local candidateX, candidateY = getPosition(tooltipPosition)
                                        x = math.clamp(candidateX, minX, maxX)
                                        y = math.clamp(candidateY, minY, maxY)
                                    end

                                    tip.Position = UDim2.fromOffset(x, y)
                                    tip.Visible = true
                                end

                                if tooltipDuration > 0 then
                                    task.delay(tooltipDuration, function()
                                        if generation == self._TooltipGeneration then hide() end
                                    end)
                                end
                            end)
                        end

                        -- Use the target's own hover events to detect entry/exit;
                        -- only the cursor-follow animation runs on RenderStepped.
                        local manager = self._Connections
                        local enter = target.MouseEnter:Connect(show)
                        local leave = target.MouseLeave:Connect(hide)
                        if manager then manager:Add(enter); manager:Add(leave) end
                        return true
                    end
                    function component:SetDependency(dependency, options)
                        if self._Destroyed then return nil end
                        options = options or {}
                        self._DependencyOptions = options
                        if self._DependencyConnection then
                            self._Connections:Remove(self._DependencyConnection, true)
                            self._DependencyConnection = nil
                        end
                        local function evaluate()
                            if self._Destroyed then return end
                            local current, expected, valid = nil, options.Value, false
                            if type(dependency) == "function" then
                                local ok, result = pcall(dependency, Uranium.StateManager:GetAll(), self)
                                valid = ok and result == true
                            elseif type(dependency) == "string" then
                                current = Uranium.StateManager:Get(dependency)
                                valid = expected ~= nil and ValuesEqual(current, expected) or (expected == nil and current == true)
                            elseif type(dependency) == "table" and dependency.GetValue then
                                local ok, result = pcall(function() return dependency:GetValue() end)
                                current = result
                                valid = ok and (expected ~= nil and ValuesEqual(current, expected) or (expected == nil and current == true))
                            elseif type(dependency) == "table" and dependency.Flag then
                                current = Uranium.StateManager:Get(dependency.Flag)
                                expected = dependency.Value
                                valid = expected ~= nil and ValuesEqual(current, expected) or (expected == nil and current == true)
                            end
                            self._DependencySatisfied = valid
                            if options.Mode == "Disable" then
                                self:SetDisabled(self._ManualDisabled == true)
                            else
                                local manualVisible = item.ManualVisible ~= false
                                self._Frame.Visible = manualVisible and valid
                                task.defer(SyncColumnsHeight)
                                self:SetDisabled(self._ManualDisabled == true)
                            end
                        end
                        if type(dependency) == "table" and dependency.OnChanged then
                            self._DependencyConnection = dependency:OnChanged(evaluate)
                        else
                            local watchedFlag = type(dependency) == "string" and dependency or (type(dependency) == "table" and dependency.Flag or nil)
                            self._DependencyConnection = Uranium:On("StateChanged", function(flag)
                                if watchedFlag == nil or watchedFlag == flag then evaluate() end
                            end)
                        end
                        if self._DependencyConnection then self._Connections:Add(self._DependencyConnection) end
                        evaluate()
                        return self._DependencyConnection
                    end
                    function component:SetContextMenu(items)
                        if self._Destroyed or type(items) ~= "table" then return false end
                        if self._ContextConnection then
                            self._Connections:Remove(self._ContextConnection, true)
                            self._ContextConnection = nil
                        end
                        self._ContextConnection = self._Frame.InputBegan:Connect(function(input)
                            if input.UserInputType == Enum.UserInputType.MouseButton2 then
                                self._Window:ShowContextMenu(items, UserInputService:GetMouseLocation())
                            end
                        end)
                        self._Connections:Add(self._ContextConnection)
                        return true
                    end
                    function component:Destroy()
                        if self._Destroyed then return end
                        self._Destroyed = true
                        if self._TooltipFrame and self._TooltipFrame.Parent then self._TooltipFrame:Destroy() end
                        if self._Frame then CancelTweensUnder(self._Frame) end
                        for index = #Uranium._ThemeBindings, 1, -1 do
                            local binding = Uranium._ThemeBindings[index]
                            local boundObject = binding and binding.Obj
                            local shouldRemove = boundObject == self._Frame or boundObject == self._TooltipFrame
                            if not shouldRemove and boundObject and self._Frame then
                                local ok, isDescendant = pcall(function() return boundObject:IsDescendantOf(self._Frame) end)
                                shouldRemove = ok and isDescendant
                            end
                            if shouldRemove or (boundObject and boundObject.Parent == nil) then
                                table.remove(Uranium._ThemeBindings, index)
                            end
                        end
                        if self._Connections then
                            for _, connection in ipairs(self._Connections.Items) do
                                ConnectionManager:Remove(connection, false)
                                for index = #Connections, 1, -1 do
                                    if Connections[index] == connection then table.remove(Connections, index) break end
                                end
                            end
                            self._Connections:Destroy()
                        end
                        if self._Frame and self._Frame.Parent then self._Frame:Destroy() end
                        item.Destroyed = true
                        for index = #Section._Items, 1, -1 do
                            if Section._Items[index] == item then table.remove(Section._Items, index) break end
                        end
                        if cfgFlag then
                            Uranium.StateManager:Unregister(cfgFlag, self)
                            if Uranium.Flags[cfgFlag] == self then Uranium.Flags[cfgFlag] = nil end
                        end
                        if self._Window then
                            for index = #self._Window._Modules, 1, -1 do
                                if self._Window._Modules[index].Toggle == self then
                                    table.remove(self._Window._Modules, index)
                                end
                            end
                            self._Window:_Emit("ComponentRemoved", self)
                            self._Window:_NotifyModulesChanged()
                        end
                        self._Events.Destroyed:Fire(self)
                        self._Events.Changed:Destroy()
                        self._Events.Destroyed:Destroy()
                        task.defer(SyncColumnsHeight)
                    end

                    if type(component.SetKey) == "function" then
                        local originalSetKey = component.SetKey
                        component.SetKey = function(self, key, silent)
                            if self._Destroyed then return false end
                            local previous = self.Value
                            local result = table.pack(originalSetKey(self, key, silent))
                            if cfgFlag then Uranium.StateManager:Sync(cfgFlag, self.Value, self) end
                            if previous ~= self.Value then
                                self._Events.Changed:Fire(self.Value, previous)
                                self._Window:_Emit("ControlChanged", self, self.Value, previous)
                            end
                            return table.unpack(result, 1, result.n)
                        end
                    end

                    if type(component.SetValue) == "function" then
                        local originalSetValue = component.SetValue
                        component.SetValue = function(self, value, silent, ...)
                            if self._Destroyed then return false end
                            local previous = self.GetValue and self:GetValue() or self.Value
                            local result = table.pack(originalSetValue(self, value, silent, ...))
                            local current = self.GetValue and self:GetValue() or self.Value
                            if cfgFlag then Uranium.StateManager:Sync(cfgFlag, current, self) end
                            if not ValuesEqual(previous, current) then
                                self._Events.Changed:Fire(current, previous)
                                self._Window:_Emit("ControlChanged", self, current, previous)
                            end
                            return table.unpack(result, 1, result.n)
                        end
                    end

                    component.Title, component.Description = cfg.Title, cfg.Description
                    component._TitleLabel, component._DescriptionLabel = cfg._TitleLabel, cfg._DescriptionLabel
                    if cfgFlag then
                        Uranium.Flags[cfgFlag] = component
                        Uranium.StateManager:Register(cfgFlag, component)
                    end
                    if cfg.Visible ~= nil then component:SetVisible(cfg.Visible == true) end
                    if cfg.Disabled ~= nil then component:SetDisabled(cfg.Disabled == true) end
                    if cfg.Tooltip then component:SetTooltip(cfg.Tooltip) end
                    if cfg.Dependency then component:SetDependency(cfg.Dependency, cfg.DependencyOptions) end
                    if cfg.ContextMenu then component:SetContextMenu(cfg.ContextMenu) end
                    Window:_Emit("ComponentAdded", component)
                end

                task.defer(SyncColumnsHeight)
                return item
            end

            function Section:AddCustom(name, cfg)
                cfg = cfg or {}
                local factory = Uranium.ComponentRegistry[name]
                if type(factory) ~= "function" then
                    warn("[Uranium] Unknown custom component: " .. tostring(name))
                    return nil
                end
                local ok, result = Uranium:SafeCallback("ComponentFactory:" .. tostring(name), factory, {
                    Parent = body,
                    Section = Section,
                    Window = Window,
                    Theme = Uranium.Theme,
                    Create = Create,
                    BindTheme = function(object, property, key) Uranium:_BindTheme(object, property, key) end,
                }, cfg)
                if not ok or type(result) ~= "table" or not result.Frame or not result.Control then
                    warn("[Uranium] Custom component factory must return { Frame = GuiObject, Control = table }")
                    return nil
                end
                RegisterItem(result.Frame, result.SearchText or cfg.Title or name, result.Control, {
                    Flag = cfg.Flag, Title = cfg.Title or name, Description = cfg.Description,
                    _TitleLabel = result.TitleLabel, _DescriptionLabel = result.DescriptionLabel,
                    Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return result.Control
            end

            -- ================================================================
            -- CONTROL: TOGGLE
            -- ================================================================
            function Section:AddToggle(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Toggle"
                local desc = cfg.Description
                local value = cfg.Default == true
                local callback = cfg.Callback

                local row = Create("TextButton", {
                    Name = "Toggle_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, desc and 50 or 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(row, 9)
                local rowStroke = AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(row, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(rowStroke, "Color", "ElementStroke")

                local textPadRight = cfg.Keybind and 112 or 58
                local tLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, desc and 7 or 0),
                    Size = UDim2.new(1, -textPadRight, 0, desc and 18 or 38),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 9,
                    Parent = row,
                })
                Uranium:_BindTheme(tLbl, "TextColor3", "TextPrimary")

                if desc then
                    local dLbl = Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(12, 26),
                        Size = UDim2.new(1, -textPadRight, 0, 15),
                        FontFace = Uranium.Fonts.Regular,
                        Text = desc,
                        TextColor3 = Uranium.Theme.TextMuted,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 9,
                        Parent = row,
                    })
                    Uranium:_BindTheme(dLbl, "TextColor3", "TextMuted")
                end

                local switch = Create("Frame", {
                    BackgroundColor3 = value and Uranium.Theme.Accent or Color3.fromRGB(48, 52, 48),
                    Position = UDim2.new(1, -48, 0.5, -10),
                    Size = UDim2.fromOffset(38, 20),
                    ZIndex = 9,
                    Parent = row,
                })
                AddCorner(switch, 10)

                local knob = Create("Frame", {
                    BackgroundColor3 = value and GetContrastColor(Uranium.Theme.Accent) or Color3.fromRGB(220, 224, 220),
                    Position = value and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
                    Size = UDim2.fromOffset(16, 16),
                    ZIndex = 10,
                    Parent = switch,
                })
                AddCorner(knob, 8)

                local ToggleObj = { Type = "Toggle", Value = value }

                Uranium:_BindThemeCallback(switch, function(T)
                    if value then
                        switch.BackgroundColor3 = T.Accent
                        knob.BackgroundColor3 = GetContrastColor(T.Accent)
                    end
                end)

                function ToggleObj:SetValue(state, silent)
                    local nextVal = state == true
                    local changed = (nextVal ~= value)
                    value = nextVal
                    ToggleObj.Value = value
                    Tween(switch, 0.16, {
                        BackgroundColor3 = value and Uranium.Theme.Accent or Color3.fromRGB(48, 52, 48),
                    })
                    TweenSpring(knob, 0.22, {
                        Position = value and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
                    })
                    Tween(knob, 0.16, {
                        BackgroundColor3 = value and GetContrastColor(Uranium.Theme.Accent) or Color3.fromRGB(220, 224, 220),
                    })
                    if changed then
                        Window:_NotifyModulesChanged()
                    end
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, value) end)
                    end
                end

                function ToggleObj:GetValue()
                    return value
                end

                if cfg.Keybind then
                    local boundKey = cfg.Keybind
                    local listening = false
                    local kbBtn = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        Position = UDim2.new(1, -102, 0.5, -11),
                        Size = UDim2.fromOffset(46, 22),
                        FontFace = Uranium.Fonts.Bold,
                        Text = FormatKeyName(boundKey),
                        TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 11,
                        AutoButtonColor = false,
                        ZIndex = 10,
                        Parent = row,
                    })
                    AddCorner(kbBtn, 6)
                    local kbStroke = AddStroke(kbBtn, Uranium.Theme.ElementStroke, 1)
                    Uranium:_BindTheme(kbBtn, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(kbStroke, "Color", "ElementStroke")

                    local kbEntry = {
                        Key = boundKey,
                        OnPress = function()
                            if not listening then
                                ToggleObj:SetValue(not value)
                            end
                        end,
                    }
                    table.insert(Window._Keybinds, kbEntry)

                    local InlineKbObj = {
                        Type = "Keybind",
                        Value = boundKey,
                        Mode = "Toggle",
                        SetKey = function(selfObj, newKey)
                            boundKey = newKey
                            selfObj.Value = newKey
                            kbEntry.Key = newKey
                            kbBtn.Text = FormatKeyName(newKey)
                            Window:_NotifyModulesChanged()
                        end,
                    }
                    if cfg.KeybindFlag then
                        Uranium.Flags[cfg.KeybindFlag] = InlineKbObj
                    elseif cfg.Flag then
                        Uranium.Flags[cfg.Flag .. "_Keybind"] = InlineKbObj
                    end

                    kbBtn.MouseButton1Click:Connect(function()
                        if listening then return end
                        listening = true
                        kbBtn.Text = "..."
                        kbBtn.TextColor3 = Uranium.Theme.Accent
                        local conn
                        conn = UserInputService.InputBegan:Connect(function(inp)
                            if inp.UserInputType == Enum.UserInputType.Keyboard then
                                if inp.KeyCode == Enum.KeyCode.Escape or inp.KeyCode == Enum.KeyCode.Backspace then
                                    InlineKbObj:SetKey(nil)
                                else
                                    InlineKbObj:SetKey(inp.KeyCode)
                                end
                                kbBtn.TextColor3 = Uranium.Theme.TextSecondary
                                listening = false
                                conn:Disconnect()
                            end
                        end)
                    end)
                end

                row.MouseEnter:Connect(function()
                    Tween(row, 0.14, { BackgroundTransparency = 0.25 })
                end)
                row.MouseLeave:Connect(function()
                    Tween(row, 0.14, { BackgroundTransparency = 0.55 })
                end)
                row.MouseButton1Click:Connect(function()
                    PulseClick(switch)
                    ToggleObj:SetValue(not value)
                end)

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = ToggleObj
                end

                if cfg.CountAsModule ~= false then
                    table.insert(Window._Modules, { Name = title, Toggle = ToggleObj })
                    Window:_NotifyModulesChanged()
                end

                RegisterItem(row, title .. " " .. (desc or ""), ToggleObj, {
                    Flag = cfg.Flag, Title = title, Description = desc, _TitleLabel = tLbl,
                    Visible = cfg.Visible, Disabled = cfg.Disabled,
                    Tooltip = cfg.Tooltip, Dependency = cfg.Dependency,
                    DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return ToggleObj
            end
            
            -- ================================================================
            -- CONTROL: SLIDER
            -- ================================================================
            function Section:AddSlider(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Slider"
                local min = cfg.Min or 0
                local max = cfg.Max or 100
                local rounding = cfg.Rounding or 0
                local suffix = tostring(cfg.Suffix or "")
                local prefix = tostring(cfg.Prefix or "")
                local value = math.clamp(cfg.Default or min, min, max)
                local callback = cfg.Callback

                local box = Create("Frame", {
                    Name = "Slider_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 52),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(box, 9)
                local boxStroke = AddStroke(box, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(box, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(boxStroke, "Color", "ElementStroke")

                local sTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 8),
                    Size = UDim2.new(1, -90, 0, 16),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 9,
                    Parent = box,
                })
                Uranium:_BindTheme(sTitle, "TextColor3", "TextPrimary")

                local valLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -86, 0, 8),
                    Size = UDim2.fromOffset(74, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = prefix .. tostring(RoundNumber(value, rounding)) .. suffix,
                    TextColor3 = Uranium.Theme.Accent,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 9,
                    Parent = box,
                })
                Uranium:_BindTheme(valLbl, "TextColor3", "Accent")

                local track = Create("TextButton", {
                    Name = "Track",
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(0, 12, 0, 33),
                    Size = UDim2.new(1, -24, 0, 7),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = box,
                })
                AddCorner(track, 4)
                Uranium:_BindTheme(track, "BackgroundColor3", "InputBg")

                local initAlpha = (value - min) / math.max(max - min, 0.0001)
                local fill = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.Accent,
                    Size = UDim2.new(initAlpha, 0, 1, 0),
                    ZIndex = 10,
                    Parent = track,
                })
                AddCorner(fill, 4)
                Uranium:_BindTheme(fill, "BackgroundColor3", "Accent")

                local thumb = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.TextPrimary,
                    Position = UDim2.new(initAlpha, -6, 0.5, -6),
                    Size = UDim2.fromOffset(12, 12),
                    ZIndex = 11,
                    Parent = track,
                })
                AddCorner(thumb, 6)

                local SliderObj = { Type = "Slider", Value = value, _Connections = CreateConnectionManager() }
                local sliding = false

                local function FormatSliderValue(current)
                    if type(cfg.FormatDisplayValue) == "function" then
                        local ok, formatted = pcall(cfg.FormatDisplayValue, SliderObj, current)
                        if ok and formatted ~= nil then return tostring(formatted) end
                    end
                    return tostring(RoundNumber(current, rounding))
                end

                function SliderObj:SetValue(v, silent)
                    local num = tonumber(v)
                    if not num then return end
                    value = RoundNumber(math.clamp(num, min, max), rounding)
                    SliderObj.Value = value
                    local alpha = (value - min) / math.max(max - min, 0.0001)
                    fill.Size = UDim2.new(alpha, 0, 1, 0)
                    thumb.Position = UDim2.new(alpha, -6, 0.5, -6)
                    valLbl.Text = prefix .. FormatSliderValue(value) .. suffix
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, value) end)
                    end
                end

                function SliderObj:GetValue()
                    return value
                end

                function SliderObj:SetMin(nextMin)
                    local number = tonumber(nextMin)
                    if not number or number >= max then return false end
                    min = number
                    self:SetValue(value, true)
                    return true
                end

                function SliderObj:SetMax(nextMax)
                    local number = tonumber(nextMax)
                    if not number or number <= min then return false end
                    max = number
                    self:SetValue(value, true)
                    return true
                end

                function SliderObj:SetSuffix(nextSuffix)
                    suffix = tostring(nextSuffix or "")
                    valLbl.Text = FormatSliderValue(value) .. suffix
                    return true
                end

                valLbl.Text = FormatSliderValue(value) .. suffix

                function SliderObj:SetPrefix(nextPrefix)
                    prefix = tostring(nextPrefix or "")
                    valLbl.Text = prefix .. FormatSliderValue(value) .. suffix
                    return true
                end

                local valueInput
                if cfg.AllowRightClickInput == true then
                    valLbl.Active = true
                    valueInput = Create("TextBox", {
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        BackgroundTransparency = 0.05,
                        Position = valLbl.Position,
                        Size = valLbl.Size,
                        FontFace = Uranium.Fonts.Bold,
                        Text = tostring(value),
                        TextColor3 = Uranium.Theme.TextPrimary,
                        TextSize = 11,
                        TextXAlignment = Enum.TextXAlignment.Right,
                        ClearTextOnFocus = false,
                        Visible = false,
                        ZIndex = 12,
                        Parent = box,
                    })
                    AddCorner(valueInput, 5)
                    Uranium:_BindTheme(valueInput, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(valueInput, "TextColor3", "TextPrimary")
                    valLbl.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton2 and not SliderObj.Disabled then
                            valueInput.Text = tostring(value)
                            valueInput.Visible = true
                            valLbl.Visible = false
                            valueInput:CaptureFocus()
                            valueInput.CursorPosition = #valueInput.Text + 1
                        end
                    end)
                    valueInput.FocusLost:Connect(function()
                        local parsed = tonumber(valueInput.Text)
                        if parsed then SliderObj:SetValue(parsed) end
                        valueInput.Visible = false
                        valLbl.Visible = true
                    end)
                end

                local function UpdateFromInput(inputPosX)
                    local rel = math.clamp((inputPosX - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
                    SliderObj:SetValue(min + (max - min) * rel)
                end

                track.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        sliding = true
                        UpdateFromInput(inp.Position.X)
                    end
                end)

                SliderObj._Connections:Add(Track(UserInputService.InputChanged:Connect(function(inp)
                    if sliding and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
                        UpdateFromInput(inp.Position.X)
                    end
                end)))

                SliderObj._Connections:Add(Track(UserInputService.InputEnded:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        sliding = false
                    end
                end)))

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = SliderObj
                end
                RegisterItem(box, title, SliderObj, { Flag = cfg.Flag, Title = title, _TitleLabel = sTitle, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return SliderObj
            end

            -- ================================================================
            -- CONTROL: DROPDOWN
            -- ================================================================
            function Section:AddDropdown(cfg)
                cfg = cfg or {}
                if cfg.Searchable == true then
                    local searchConfig = table.clone(cfg)
                    searchConfig.Searchable = nil
                    return self:AddSearchDropdown(searchConfig)
                end
                local title = cfg.Title or "Dropdown"
                local function NormalizeValues(raw)
                    local normalized = {}
                    if type(raw) ~= "table" then return normalized end
                    if #raw > 0 then
                        for _, option in ipairs(raw) do table.insert(normalized, option) end
                    else
                        for value, label in pairs(raw) do
                            table.insert(normalized, { _UraniumOption = true, Value = value, Label = tostring(label) })
                        end
                        table.sort(normalized, function(left, right)
                            return tostring(left.Label) < tostring(right.Label)
                        end)
                    end
                    return normalized
                end
                local values = NormalizeValues(cfg.Values or {})
                local function GetOptionValue(option)
                    if type(option) == "table" then
                        if option._UraniumOption then return option.Value end
                        if option.Value ~= nil then return option.Value end
                    end
                    return option
                end
                local function GetOptionLabel(option)
                    if type(option) == "table" then
                        return tostring(option.Label or option.Title or option.Name or GetOptionValue(option))
                    end
                    return tostring(option)
                end
                local function FormatDropdownValue(value, option)
                    if type(cfg.FormatDisplayValue) == "function" then
                        local ok, formatted = pcall(cfg.FormatDisplayValue, value, option)
                        if ok and formatted ~= nil then return tostring(formatted) end
                    end
                    return GetOptionLabel(option or value)
                end
                local valueImages = table.clone(cfg.ValueImages or {})
                local multi = cfg.Multi == true
                local callback = cfg.Callback
                local opened = false
                local disabledValues = {}
                for key, entry in pairs(cfg.DisabledValues or {}) do
                    if type(key) == "number" then
                        disabledValues[entry] = true
                    elseif entry == true then
                        disabledValues[key] = true
                    end
                end

                local selected = multi and {} or cfg.Default
                if multi and type(cfg.Default) == "table" then
                    for key, entry in pairs(cfg.Default) do
                        if type(key) == "number" then
                            selected[entry] = true
                        elseif entry == true then
                            selected[key] = true
                        end
                    end
                end

                local container = Create("Frame", {
                    Name = "Dropdown_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ClipsDescendants = true,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(container, 9)
                local contStroke = AddStroke(container, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(container, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(contStroke, "Color", "ElementStroke")

                local headerBtn = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = container,
                })

                local dTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.48, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                Uranium:_BindTheme(dTitle, "TextColor3", "TextPrimary")

                local selLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0.48, 0, 0, 0),
                    Size = UDim2.new(0.52, -32, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    Text = "",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                Uranium:_BindTheme(selLbl, "TextColor3", "TextSecondary")

                local chevron = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -24, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                ApplyIcon(chevron, "chevron-down", Uranium.Theme.TextMuted)

                local tray = Create("Frame", {
                    Name = "Tray",
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 38),
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Visible = false,
                    ZIndex = 9,
                    Parent = container,
                }, {
                    Create("UIPadding", {
                        PaddingLeft = UDim.new(0, 8),
                        PaddingRight = UDim.new(0, 8),
                        PaddingBottom = UDim.new(0, 8),
                        PaddingTop = UDim.new(0, 2),
                    }),
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Vertical,
                        Padding = UDim.new(0, 4),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })

                local DropdownObj = { Type = "Dropdown", Multi = multi, Value = selected }

                local function UpdateDisplay()
                    if multi then
                        local list = {}
                        for _, opt in ipairs(values) do
                            local optionValue = GetOptionValue(opt)
                            if selected[optionValue] then
                                table.insert(list, FormatDropdownValue(optionValue, opt))
                            end
                        end
                        selLbl.Text = (#list > 0) and table.concat(list, ", ") or "None"
                    else
                        local displayValue
                        for _, opt in ipairs(values) do
                            if GetOptionValue(opt) == selected then
                                displayValue = FormatDropdownValue(selected, opt)
                                break
                            end
                        end
                        selLbl.Text = selected ~= nil and (displayValue or FormatDropdownValue(selected)) or "Select..."
                    end
                end

                local optionButtons = {}
                local function RebuildOptions()
                    for _, b in ipairs(optionButtons) do b:Destroy() end
                    table.clear(optionButtons)

                    for _, opt in ipairs(values) do
                        local optionValue = GetOptionValue(opt)
                        local isSel = multi and (selected[optionValue] == true) or (selected == optionValue)
                        local optionLabel = GetOptionLabel(opt)
                        local isDisabled = disabledValues[optionValue] == true or disabledValues[optionLabel] == true
                        local optBtn = Create("TextButton", {
                            BackgroundColor3 = isSel and Uranium.Theme.AccentDark or Uranium.Theme.InputBg,
                            BackgroundTransparency = isDisabled and 0.45 or 0,
                            Size = UDim2.new(1, 0, 0, 30),
                            Text = "",
                            AutoButtonColor = not isDisabled,
                            Active = not isDisabled,
                            Selectable = not isDisabled,
                            ZIndex = 10,
                            Parent = tray,
                        })
                        AddCorner(optBtn, 7)

                        local valueImage = valueImages[optionValue]
                        if valueImage then
                            local image = Create("ImageLabel", {
                                BackgroundTransparency = 1,
                                Position = UDim2.fromOffset(8, 7),
                                Size = UDim2.fromOffset(16, 16),
                                ZIndex = 11,
                                Parent = optBtn,
                            })
                            ApplyIcon(image, valueImage, Uranium.Theme.TextSecondary)
                        end

                        Create("TextLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.fromOffset(valueImage and 32 or 10, 0),
                            Size = UDim2.new(1, valueImage and -56 or -34, 1, 0),
                            FontFace = isSel and Uranium.Fonts.Bold or Uranium.Fonts.Regular,
                            Text = FormatDropdownValue(optionValue, opt),
                            TextColor3 = isDisabled and Uranium.Theme.TextMuted or (isSel and Uranium.Theme.Accent or Uranium.Theme.TextSecondary),
                            TextSize = 12,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            TextTruncate = Enum.TextTruncate.AtEnd,
                            ZIndex = 11,
                            Parent = optBtn,
                        })

                        local checkImg = Create("ImageLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.new(1, -24, 0.5, -7),
                            Size = UDim2.fromOffset(14, 14),
                            ZIndex = 11,
                            Parent = optBtn,
                        })
                        ApplyIcon(checkImg, "check", Uranium.Theme.Accent)
                        checkImg.Visible = isSel

                        optBtn.MouseButton1Click:Connect(function()
                            if isDisabled then return end
                            if multi then
                                local previous = table.clone(selected)
                                selected[optionValue] = not selected[optionValue]
                                DropdownObj.Value = selected
                                DropdownObj:NotifyChanged(selected, previous)
                                UpdateDisplay()
                                RebuildOptions()
                                if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end) end
                            else
                                local previous = selected
                                selected = optionValue
                                DropdownObj.Value = selected
                                DropdownObj:NotifyChanged(selected, previous)
                                UpdateDisplay()
                                RebuildOptions()
                                opened = false
                                tray.Visible = false
                                Tween(chevron, 0.16, { Rotation = 0 })
                                task.defer(SyncColumnsHeight)
                                if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end) end
                            end
                        end)

                        table.insert(optionButtons, optBtn)
                    end
                    task.defer(SyncColumnsHeight)
                end

                Uranium:_BindThemeCallback(container, RebuildOptions)

                function DropdownObj:SetValues(newValues)
                    values = NormalizeValues(newValues or {})
                    UpdateDisplay()
                    RebuildOptions()
                    return true
                end

                function DropdownObj:AddValues(newValues)
                    for _, entry in ipairs(NormalizeValues(newValues or {})) do table.insert(values, entry) end
                    UpdateDisplay()
                    RebuildOptions()
                    return true
                end

                function DropdownObj:SetValueImages(images)
                    valueImages = table.clone(images or {})
                    RebuildOptions()
                    return true
                end

                function DropdownObj:AddValueImages(images)
                    for value, image in pairs(images or {}) do valueImages[value] = image end
                    RebuildOptions()
                    return true
                end

                function DropdownObj:GetValueImage(value)
                    return valueImages[value]
                end

                function DropdownObj:SetText(nextTitle)
                    title = tostring(nextTitle or "")
                    dTitle.Text = title
                    return true
                end

                function DropdownObj:SetDisabledValues(nextValues)
                    table.clear(disabledValues)
                    for key, entry in pairs(nextValues or {}) do
                        if type(key) == "number" then
                            disabledValues[entry] = true
                        elseif entry == true then
                            disabledValues[key] = true
                        end
                    end
                    RebuildOptions()
                    return true
                end

                function DropdownObj:AddDisabledValues(nextValues)
                    for key, entry in pairs(nextValues or {}) do
                        if type(key) == "number" then
                            disabledValues[entry] = true
                        elseif entry == true then
                            disabledValues[key] = true
                        end
                    end
                    RebuildOptions()
                    return true
                end

                function DropdownObj:GetActiveValues()
                    local active = {}
                    for _, entry in ipairs(values) do
                        local value = GetOptionValue(entry)
                        if not disabledValues[value] and not disabledValues[GetOptionLabel(entry)] then
                            table.insert(active, value)
                        end
                    end
                    return active
                end

                function DropdownObj:SetValue(val, silent)
                    if multi and type(val) == "table" then
                        selected = {}
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                selected[v] = true
                            elseif v == true then
                                selected[k] = true
                            end
                        end
                    else
                        selected = val
                    end
                    DropdownObj.Value = selected
                    UpdateDisplay()
                    RebuildOptions()
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end)
                    end
                end

                function DropdownObj:GetValue()
                    return selected
                end

                headerBtn.MouseButton1Click:Connect(function()
                    opened = not opened
                    tray.Visible = opened
                    Tween(chevron, 0.18, { Rotation = opened and 180 or 0 })
                    task.defer(SyncColumnsHeight)
                end)

                UpdateDisplay()
                RebuildOptions()

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = DropdownObj
                end
                local searchableOptions = {}
                for _, option in ipairs(values) do table.insert(searchableOptions, GetOptionLabel(option)) end
                RegisterItem(container, title .. " " .. table.concat(searchableOptions, " "), DropdownObj, {
                    Flag = cfg.Flag, Title = title, Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions,
                    ContextMenu = cfg.ContextMenu,
                })
                return DropdownObj
            end

            -- ================================================================
            -- CONTROL: OPTIMIZED SEARCH DROPDOWN (RECYCLED NODES + MULTI)
            -- ================================================================
            function Section:AddSearchDropdown(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Search Dropdown"
                local function NormalizeValues(raw)
                    local normalized = {}
                    if type(raw) ~= "table" then return normalized end
                    if #raw > 0 then
                        for _, option in ipairs(raw) do table.insert(normalized, option) end
                    else
                        for value, label in pairs(raw) do
                            table.insert(normalized, { _UraniumOption = true, Value = value, Label = tostring(label) })
                        end
                        table.sort(normalized, function(left, right) return left.Label < right.Label end)
                    end
                    return normalized
                end
                local function GetOptionValue(option)
                    if type(option) == "table" then
                        if option._UraniumOption then return option.Value end
                        if option.Value ~= nil then return option.Value end
                    end
                    return option
                end
                local function GetOptionLabel(option)
                    if type(option) == "table" then
                        return tostring(option.Label or option.Title or option.Name or GetOptionValue(option))
                    end
                    return tostring(option)
                end
                local function FormatOption(value, option)
                    if type(cfg.FormatDisplayValue) == "function" then
                        local ok, formatted = pcall(cfg.FormatDisplayValue, value, option)
                        if ok and formatted ~= nil then return tostring(formatted) end
                    end
                    return GetOptionLabel(option or value)
                end
                local values = NormalizeValues(cfg.Values or {})
                local disabledValues = {}
                for key, entry in pairs(cfg.DisabledValues or {}) do
                    if type(key) == "number" then disabledValues[entry] = true
                    elseif entry == true then disabledValues[key] = true end
                end
                local valueImages = table.clone(cfg.ValueImages or {})
                local multi = cfg.Multi == true
                local maxVisibleHeight = math.max(60, tonumber(cfg.MaxHeight) or 172)
                local callback = cfg.Callback
                local opened = false
                local searchQuery = ""

                local selected = multi and {} or cfg.Default
                if multi and type(cfg.Default) == "table" then
                    for key, entry in pairs(cfg.Default) do
                        if type(key) == "number" then selected[entry] = true
                        elseif entry == true then selected[key] = true end
                    end
                end

                local DropdownObj = { Type = "Dropdown", Multi = multi, Value = selected }

                local container = Create("Frame", {
                    Name = "SearchDropdown_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 38),
                    ClipsDescendants = true,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(container, 9)
                local contStroke = AddStroke(container, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(container, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(contStroke, "Color", "ElementStroke")

                local headerBtn = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = container,
                })

                local dTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.45, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                Uranium:_BindTheme(dTitle, "TextColor3", "TextPrimary")

                local selLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0.45, 0, 0, 0),
                    Size = UDim2.new(0.55, -32, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    Text = "",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                Uranium:_BindTheme(selLbl, "TextColor3", "TextSecondary")

                local chevron = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -24, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    ZIndex = 10,
                    Parent = headerBtn,
                })
                ApplyIcon(chevron, "chevron-down", Uranium.Theme.TextMuted)

                local tray = Create("Frame", {
                    Name = "Tray",
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 38),
                    Size = UDim2.new(1, 0, 0, 0),
                    Visible = false,
                    ZIndex = 9,
                    Parent = container,
                }, {
                    Create("UIPadding", {
                        PaddingLeft = UDim.new(0, 8),
                        PaddingRight = UDim.new(0, 8),
                        PaddingBottom = UDim.new(0, 8),
                        PaddingTop = UDim.new(0, 2),
                    }),
                })

                local searchWrap = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Size = UDim2.new(1, 0, 0, 28),
                    ZIndex = 10,
                    Parent = tray,
                })
                AddCorner(searchWrap, 7)
                local searchSt = AddStroke(searchWrap, Uranium.Theme.ElementStroke, 1)
                Uranium:_BindTheme(searchWrap, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(searchSt, "Color", "ElementStroke")

                local sIco = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(8, 7),
                    Size = UDim2.fromOffset(14, 14),
                    ZIndex = 11,
                    Parent = searchWrap,
                })
                ApplyIcon(sIco, "search", Uranium.Theme.TextMuted)

                local filterBox = Create("TextBox", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(28, 0),
                    Size = UDim2.new(1, -54, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    PlaceholderText = "Search options...",
                    PlaceholderColor3 = Uranium.Theme.TextMuted,
                    Text = "",
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ClearTextOnFocus = false,
                    ZIndex = 11,
                    Parent = searchWrap,
                })
                Uranium:_BindTheme(filterBox, "TextColor3", "TextPrimary")

                local clearFilterBtn = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -24, 0.5, -9),
                    Size = UDim2.fromOffset(18, 18),
                    Text = "",
                    Visible = false,
                    AutoButtonColor = false,
                    ZIndex = 11,
                    Parent = searchWrap,
                })
                local clearFilterIco = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(12, 12),
                    Position = UDim2.fromScale(0.5, 0.5),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    ZIndex = 12,
                    Parent = clearFilterBtn,
                })
                ApplyIcon(clearFilterIco, "x", Uranium.Theme.TextMuted)

                local listOffsetY = 34
                local selectFilteredBtn, clearSelBtn

                if multi then
                    local actionRow = Create("Frame", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(0, 34),
                        Size = UDim2.new(1, 0, 0, 24),
                        ZIndex = 10,
                        Parent = tray,
                    })

                    selectFilteredBtn = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        Size = UDim2.new(0.5, -3, 1, 0),
                        FontFace = Uranium.Fonts.Medium,
                        Text = "Select All",
                        TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 11,
                        AutoButtonColor = false,
                        ZIndex = 11,
                        Parent = actionRow,
                    })
                    AddCorner(selectFilteredBtn, 6)
                    local sSt = AddStroke(selectFilteredBtn, Uranium.Theme.ElementStroke, 1)
                    Uranium:_BindTheme(selectFilteredBtn, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(sSt, "Color", "ElementStroke")

                    clearSelBtn = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        Position = UDim2.new(0.5, 3, 0, 0),
                        Size = UDim2.new(0.5, -3, 1, 0),
                        FontFace = Uranium.Fonts.Medium,
                        Text = "Clear",
                        TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 11,
                        AutoButtonColor = false,
                        ZIndex = 11,
                        Parent = actionRow,
                    })
                    AddCorner(clearSelBtn, 6)
                    local cSt = AddStroke(clearSelBtn, Uranium.Theme.ElementStroke, 1)
                    Uranium:_BindTheme(clearSelBtn, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(cSt, "Color", "ElementStroke")

                    listOffsetY = 64
                end

                local scrollList = Create("ScrollingFrame", {
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Position = UDim2.fromOffset(0, listOffsetY),
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                    ScrollBarThickness = 3,
                    ScrollBarImageColor3 = Color3.fromRGB(70, 76, 70),
                    ZIndex = 10,
                    Parent = tray,
                }, {
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Vertical,
                        Padding = UDim.new(0, 4),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })

                local emptyLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 28),
                    FontFace = Uranium.Fonts.Regular,
                    Text = "No matching options",
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 12,
                    Visible = false,
                    ZIndex = 11,
                    Parent = scrollList,
                })
                Uranium:_BindTheme(emptyLbl, "TextColor3", "TextMuted")

                local nodes = {}
                local visibleCount = 0

                local function UpdateDisplay()
                    if multi then
                        local active = {}
                        for _, opt in ipairs(values) do
                            local optionValue = GetOptionValue(opt)
                            if selected[optionValue] then
                                table.insert(active, FormatOption(optionValue, opt))
                            end
                        end
                        if #active == 0 then
                            selLbl.Text = "None"
                        elseif #active <= 2 then
                            selLbl.Text = table.concat(active, ", ")
                        else
                            selLbl.Text = string.format("%s, %s +%d", active[1], active[2], #active - 2)
                        end
                    else
                        local displayValue
                        for _, opt in ipairs(values) do
                            if GetOptionValue(opt) == selected then
                                displayValue = FormatOption(selected, opt)
                                break
                            end
                        end
                        selLbl.Text = selected ~= nil and (displayValue or tostring(selected)) or "Select..."
                    end
                end

                local function UpdateTrayHeight(animated)
                    local rowsH = (visibleCount > 0) and (visibleCount * 30 + (visibleCount - 1) * 4) or 28
                    local listH = math.min(rowsH, maxVisibleHeight)
                    scrollList.Size = UDim2.new(1, 0, 0, listH)

                    local trayH = listOffsetY + listH + 10
                    tray.Size = UDim2.new(1, 0, 0, trayH)
                    local targetTotal = opened and (38 + trayH) or 38

                    if animated then
                        local tw = Tween(container, 0.2, { Size = UDim2.new(1, 0, 0, targetTotal) })
                        if tw then
                            tw.Completed:Connect(function()
                                if not opened then tray.Visible = false end
                                SyncColumnsHeight()
                            end)
                        end
                    else
                        container.Size = UDim2.new(1, 0, 0, targetTotal)
                        tray.Visible = opened
                    end
                    task.defer(SyncColumnsHeight)
                end

                local function PaintNodes()
                    local T = Uranium.Theme
                    for _, node in ipairs(nodes) do
                        local isSel = multi and (selected[node.Value] == true) or (selected == node.Value)
                        node.Button.BackgroundColor3 = isSel and T.AccentDark or T.InputBg
                        node.Button.BackgroundTransparency = node.Disabled and 0.45 or 0
                        node.Label.TextColor3 = node.Disabled and T.TextMuted or (isSel and T.Accent or T.TextSecondary)
                        node.Label.FontFace = isSel and Uranium.Fonts.Bold or Uranium.Fonts.Regular
                        node.Check.Visible = isSel
                        node.Check.ImageColor3 = T.Accent
                    end
                end

                local function ApplyFilter()
                    local q = string.lower(searchQuery)
                    visibleCount = 0
                    for _, node in ipairs(nodes) do
                        local match = (q == "") or (string.find(node.Lower, q, 1, true) ~= nil)
                        node.Button.Visible = match
                        if match then visibleCount += 1 end
                    end
                    emptyLbl.Visible = (visibleCount == 0)
                    if selectFilteredBtn then
                        selectFilteredBtn.Text = (q ~= "") and "Select Filtered" or "Select All"
                    end
                    if opened then
                        UpdateTrayHeight(false)
                    end
                end

                local function BuildNodes()
                    for _, node in ipairs(nodes) do
                        node.Button:Destroy()
                    end
                    table.clear(nodes)

                    for idx, opt in ipairs(values) do
                        local optionValue = GetOptionValue(opt)
                        local optStr = FormatOption(optionValue, opt)
                        local optionLabel = GetOptionLabel(opt)
                        local isDisabled = disabledValues[optionValue] == true or disabledValues[optionLabel] == true
                        local optBtn = Create("TextButton", {
                            BackgroundColor3 = Uranium.Theme.InputBg,
                            BackgroundTransparency = isDisabled and 0.45 or 0,
                            Size = UDim2.new(1, -4, 0, 30),
                            Text = "",
                            AutoButtonColor = not isDisabled,
                            Active = not isDisabled,
                            Selectable = not isDisabled,
                            LayoutOrder = idx,
                            ZIndex = 11,
                            Parent = scrollList,
                        })
                        AddCorner(optBtn, 7)

                        local valueImage = valueImages[optionValue]
                        if valueImage then
                            local image = Create("ImageLabel", {
                                BackgroundTransparency = 1,
                                Position = UDim2.fromOffset(8, 7),
                                Size = UDim2.fromOffset(16, 16),
                                ZIndex = 12,
                                Parent = optBtn,
                            })
                            ApplyIcon(image, valueImage, Uranium.Theme.TextSecondary)
                        end
                        local lbl = Create("TextLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.fromOffset(valueImage and 32 or 10, 0),
                            Size = UDim2.new(1, valueImage and -56 or -34, 1, 0),
                            FontFace = Uranium.Fonts.Regular,
                            Text = optStr,
                            TextColor3 = isDisabled and Uranium.Theme.TextMuted or Uranium.Theme.TextSecondary,
                            TextSize = 12,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            TextTruncate = Enum.TextTruncate.AtEnd,
                            ZIndex = 12,
                            Parent = optBtn,
                        })

                        local checkImg = Create("ImageLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.new(1, -24, 0.5, -7),
                            Size = UDim2.fromOffset(14, 14),
                            Visible = false,
                            ZIndex = 12,
                            Parent = optBtn,
                        })
                        ApplyIcon(checkImg, "check", Uranium.Theme.Accent)

                        optBtn.MouseButton1Click:Connect(function()
                            if isDisabled then return end
                            if multi then
                                local previous = table.clone(selected)
                                selected[optionValue] = not selected[optionValue]
                                DropdownObj.Value = selected
                                DropdownObj:NotifyChanged(selected, previous)
                                UpdateDisplay()
                                PaintNodes()
                                if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end) end
                            else
                                local previous = selected
                                selected = optionValue
                                DropdownObj.Value = selected
                                DropdownObj:NotifyChanged(selected, previous)
                                UpdateDisplay()
                                PaintNodes()
                                opened = false
                                Tween(chevron, 0.18, { Rotation = 0 })
                                UpdateTrayHeight(true)
                                if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end) end
                            end
                        end)

                        table.insert(nodes, {
                            Value = optionValue,
                            LabelText = optStr,
                            Lower = string.lower(optionLabel .. " " .. optStr),
                            Disabled = isDisabled,
                            Button = optBtn,
                            Label = lbl,
                            Check = checkImg,
                        })
                    end

                    PaintNodes()
                    ApplyFilter()
                end

                if selectFilteredBtn then
                    selectFilteredBtn.MouseButton1Click:Connect(function()
                        PulseClick(selectFilteredBtn)
                        for _, node in ipairs(nodes) do
                            if node.Button.Visible and not node.Disabled then
                                selected[node.Value] = true
                            end
                        end
                        DropdownObj:SetValue(selected)
                    end)
                    clearSelBtn.MouseButton1Click:Connect(function()
                        PulseClick(clearSelBtn)
                        table.clear(selected)
                        DropdownObj:SetValue(selected)
                    end)
                end

                filterBox.Focused:Connect(function()
                    Tween(searchSt, 0.14, { Color = Uranium.Theme.Accent })
                end)
                filterBox.FocusLost:Connect(function()
                    Tween(searchSt, 0.14, { Color = Uranium.Theme.ElementStroke })
                end)

                local localDebounce = 0
                filterBox:GetPropertyChangedSignal("Text"):Connect(function()
                    searchQuery = filterBox.Text or ""
                    clearFilterBtn.Visible = searchQuery ~= ""
                    localDebounce += 1
                    local id = localDebounce
                    task.delay(0.04, function()
                        if id == localDebounce then
                            ApplyFilter()
                        end
                    end)
                end)

                clearFilterBtn.MouseButton1Click:Connect(function()
                    filterBox.Text = ""
                end)

                Uranium:_BindThemeCallback(container, PaintNodes)

                function DropdownObj:SetValues(newValues)
                    values = NormalizeValues(newValues or {})
                    UpdateDisplay()
                    BuildNodes()
                    return true
                end

                function DropdownObj:AddValues(newValues)
                    for _, option in ipairs(NormalizeValues(newValues or {})) do table.insert(values, option) end
                    UpdateDisplay()
                    BuildNodes()
                    return true
                end

                function DropdownObj:SetDisabledValues(nextValues)
                    table.clear(disabledValues)
                    for key, entry in pairs(nextValues or {}) do
                        if type(key) == "number" then disabledValues[entry] = true
                        elseif entry == true then disabledValues[key] = true end
                    end
                    BuildNodes()
                    return true
                end

                function DropdownObj:AddDisabledValues(nextValues)
                    for key, entry in pairs(nextValues or {}) do
                        if type(key) == "number" then disabledValues[entry] = true
                        elseif entry == true then disabledValues[key] = true end
                    end
                    BuildNodes()
                    return true
                end

                function DropdownObj:GetActiveValues()
                    local active = {}
                    for _, option in ipairs(values) do
                        local value = GetOptionValue(option)
                        if not disabledValues[value] and not disabledValues[GetOptionLabel(option)] then
                            table.insert(active, value)
                        end
                    end
                    return active
                end

                function DropdownObj:SetValueImages(images)
                    valueImages = table.clone(images or {})
                    BuildNodes()
                    return true
                end

                function DropdownObj:AddValueImages(images)
                    for value, image in pairs(images or {}) do valueImages[value] = image end
                    BuildNodes()
                    return true
                end

                function DropdownObj:GetValueImage(value)
                    return valueImages[value]
                end

                function DropdownObj:SetText(nextTitle)
                    title = tostring(nextTitle or "")
                    dTitle.Text = title
                    return true
                end

                function DropdownObj:SetValue(val, silent)
                    if multi and type(val) == "table" then
                        selected = {}
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                selected[v] = true
                            elseif v == true then
                                selected[k] = true
                            end
                        end
                    else
                        selected = val
                    end
                    DropdownObj.Value = selected
                    UpdateDisplay()
                    PaintNodes()
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end)
                    end
                end

                function DropdownObj:GetValue()
                    return selected
                end

                headerBtn.MouseButton1Click:Connect(function()
                    opened = not opened
                    if opened then tray.Visible = true end
                    Tween(chevron, 0.18, { Rotation = opened and 180 or 0 })
                    UpdateTrayHeight(true)
                end)

                UpdateDisplay()
                BuildNodes()

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = DropdownObj
                end
                local searchableOptions = {}
                for _, option in ipairs(values) do
                    table.insert(searchableOptions, GetOptionLabel(option))
                end
                RegisterItem(container, title .. " " .. table.concat(searchableOptions, " "), DropdownObj, {
                    Flag = cfg.Flag, Title = title, Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions,
                    ContextMenu = cfg.ContextMenu,
                })
                return DropdownObj
            end

            function Section:AddSearchableDropdown(cfg)
                return self:AddSearchDropdown(cfg or {})
            end

            -- ================================================================
            -- CONTROL: OPTIMIZED LIVE PLAYER LIST (POOLED + DISTANCE + ACTIONS)
            -- ================================================================
            function Section:AddPlayerList(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Players"
                local excludeLocal = cfg.ExcludeLocalPlayer ~= false
                local multi = cfg.Multi == true
                local showDistance = cfg.ShowDistance ~= false
                local actions = cfg.Actions
                local listHeight = cfg.Height or 180
                local callback = cfg.Callback
                local searchQuery = ""

                local selected = multi and {} or nil
                local hasActions = type(actions) == "table" and #actions > 0
                local extraH = hasActions and 34 or 0

                local wrap = Create("Frame", {
                    Name = "PlayerList_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, listHeight + 66 + extraH),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(wrap, 9)
                local wrapStroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(wrapStroke, "Color", "ElementStroke")

                local topHeader = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 32),
                    ZIndex = 9,
                    Parent = wrap,
                })

                local pTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.65, -12, 1, 0),
                    FontFace = Uranium.Fonts.Bold,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 10,
                    Parent = topHeader,
                })
                Uranium:_BindTheme(pTitle, "TextColor3", "TextPrimary")

                local countLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0.65, 0, 0, 0),
                    Size = UDim2.new(0.35, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = "0 online",
                    TextColor3 = Uranium.Theme.Accent,
                    TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 10,
                    Parent = topHeader,
                })
                Uranium:_BindTheme(countLbl, "TextColor3", "Accent")

                local searchWrap = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.fromOffset(8, 32),
                    Size = UDim2.new(1, -16, 0, 26),
                    ZIndex = 9,
                    Parent = wrap,
                })
                AddCorner(searchWrap, 7)
                local searchSt = AddStroke(searchWrap, Uranium.Theme.ElementStroke, 1)
                Uranium:_BindTheme(searchWrap, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(searchSt, "Color", "ElementStroke")

                local pSearchBox = Create("TextBox", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(10, 0),
                    Size = UDim2.new(1, -20, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    PlaceholderText = "Search display or @username...",
                    PlaceholderColor3 = Uranium.Theme.TextMuted,
                    Text = "",
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ClearTextOnFocus = false,
                    ZIndex = 10,
                    Parent = searchWrap,
                })
                Uranium:_BindTheme(pSearchBox, "TextColor3", "TextPrimary")

                local scroll = Create("ScrollingFrame", {
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Position = UDim2.fromOffset(8, 64),
                    Size = UDim2.new(1, -16, 0, listHeight - 6),
                    AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                    ScrollBarThickness = 3,
                    ScrollBarImageColor3 = Color3.fromRGB(70, 76, 70),
                    ZIndex = 9,
                    Parent = wrap,
                }, {
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Vertical,
                        Padding = UDim.new(0, 4),
                        SortOrder = Enum.SortOrder.Name,
                    }),
                })

                local PlayerListObj = { Type = "Dropdown", Multi = multi, Value = selected, _Connections = CreateConnectionManager() }
                local playerNodes = {}

                local function GetSelectedList()
                    local out = {}
                    if multi then
                        for name, active in pairs(selected) do
                            if active then
                                local p = Players:FindFirstChild(name)
                                if p then table.insert(out, p) end
                            end
                        end
                    elseif selected then
                        local p = Players:FindFirstChild(selected)
                        if p then table.insert(out, p) end
                    end
                    return out
                end

                local function PaintNode(node)
                    local T = Uranium.Theme
                    local user = node.Player.Name
                    local isSel = multi and (selected[user] == true) or (selected == user)
                    node.Row.BackgroundColor3 = isSel and T.AccentDark or T.InputBg
                    node.NameLbl.TextColor3 = isSel and T.Accent or T.TextPrimary
                    node.SubLbl.TextColor3 = T.TextMuted
                    node.Check.Visible = isSel
                    node.Check.ImageColor3 = T.Accent
                end

                local function UpdateCounter()
                    local total = 0
                    for _ in pairs(playerNodes) do
                        total += 1
                    end
                    countLbl.Text = tostring(total) .. " online"
                end

                local function ApplyFilter()
                    local q = string.lower(searchQuery)
                    for _, node in pairs(playerNodes) do
                        node.Row.Visible = (q == "") or (string.find(node.SearchKey, q, 1, true) ~= nil)
                    end
                end

                local function AddPlayerRow(plr)
                    if excludeLocal and plr == LocalPlayer then return end
                    if playerNodes[plr.UserId] then return end

                    local user = plr.Name
                    local display = plr.DisplayName

                    local row = Create("TextButton", {
                        Name = string.lower(display) .. "_" .. tostring(plr.UserId),
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        Size = UDim2.new(1, -4, 0, 38),
                        Text = "",
                        AutoButtonColor = false,
                        ZIndex = 10,
                        Parent = scroll,
                    })
                    AddCorner(row, 8)

                    local av = Create("ImageLabel", {
                        BackgroundColor3 = Uranium.Theme.CardBg,
                        Position = UDim2.fromOffset(6, 5),
                        Size = UDim2.fromOffset(28, 28),
                        Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(plr.UserId) .. "&w=60&h=60",
                        ScaleType = Enum.ScaleType.Crop,
                        ZIndex = 11,
                        Parent = row,
                    })
                    AddCorner(av, 14)

                    local nameLbl = Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(42, 4),
                        Size = UDim2.new(1, showDistance and -112 or -70, 0, 15),
                        FontFace = Uranium.Fonts.Bold,
                        Text = display,
                        TextColor3 = Uranium.Theme.TextPrimary,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 11,
                        Parent = row,
                    })

                    local subLbl = Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(42, 19),
                        Size = UDim2.new(1, showDistance and -112 or -70, 0, 13),
                        FontFace = Uranium.Fonts.Regular,
                        Text = "@" .. user,
                        TextColor3 = Uranium.Theme.TextMuted,
                        TextSize = 10,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 11,
                        Parent = row,
                    })

                    local distLbl
                    if showDistance then
                        distLbl = Create("TextLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.new(1, -74, 0, 0),
                            Size = UDim2.new(0, 46, 1, 0),
                            FontFace = Uranium.Fonts.Medium,
                            Text = "--",
                            TextColor3 = Uranium.Theme.TextMuted,
                            TextSize = 10,
                            TextXAlignment = Enum.TextXAlignment.Right,
                            ZIndex = 11,
                            Parent = row,
                        })
                    end

                    local check = Create("ImageLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.new(1, -22, 0.5, -7),
                        Size = UDim2.fromOffset(14, 14),
                        Visible = false,
                        ZIndex = 11,
                        Parent = row,
                    })
                    ApplyIcon(check, "check", Uranium.Theme.Accent)

                    local node = {
                        Player = plr,
                        Row = row,
                        NameLbl = nameLbl,
                        SubLbl = subLbl,
                        DistLbl = distLbl,
                        Check = check,
                        SearchKey = string.lower(display .. " " .. user),
                    }
                    playerNodes[plr.UserId] = node

                    row.MouseButton1Click:Connect(function()
                        if multi then
                            selected[user] = not selected[user]
                        else
                            selected = (selected == user) and nil or user
                        end
                        PlayerListObj.Value = selected
                        for _, n in pairs(playerNodes) do
                            PaintNode(n)
                        end
                        if callback then
                            task.spawn(function() Uranium:SafeCallback("Control", callback, selected, plr) end)
                        end
                    end)

                    PaintNode(node)
                    ApplyFilter()
                    UpdateCounter()
                end

                local function RemovePlayerRow(plr)
                    local node = playerNodes[plr.UserId]
                    if node then
                        node.Row:Destroy()
                        playerNodes[plr.UserId] = nil
                    end
                    if multi then
                        selected[plr.Name] = nil
                    elseif selected == plr.Name then
                        selected = nil
                    end
                    UpdateCounter()
                end

                if hasActions then
                    local actionBar = Create("Frame", {
                        BackgroundTransparency = 1,
                        Position = UDim2.new(0, 8, 1, -32),
                        Size = UDim2.new(1, -16, 0, 26),
                        ZIndex = 9,
                        Parent = wrap,
                    }, {
                        Create("UIListLayout", {
                            FillDirection = Enum.FillDirection.Horizontal,
                            Padding = UDim.new(0, 6),
                            SortOrder = Enum.SortOrder.LayoutOrder,
                        }),
                    })

                    local actCount = #actions
                    local gapTotal = 6 * (actCount - 1)
                    for i, act in ipairs(actions) do
                        local aBtn = Create("TextButton", {
                            BackgroundColor3 = Uranium.Theme.InputBg,
                            Size = UDim2.new(1 / actCount, -(gapTotal / actCount), 1, 0),
                            FontFace = Uranium.Fonts.Bold,
                            Text = act.Title or "Action",
                            TextColor3 = Uranium.Theme.TextPrimary,
                            TextSize = 11,
                            AutoButtonColor = false,
                            LayoutOrder = i,
                            ZIndex = 10,
                            Parent = actionBar,
                        })
                        AddCorner(aBtn, 6)
                        local aSt = AddStroke(aBtn, Uranium.Theme.ElementStroke, 1)
                        Uranium:_BindTheme(aBtn, "BackgroundColor3", "InputBg")
                        Uranium:_BindTheme(aBtn, "TextColor3", "TextPrimary")
                        Uranium:_BindTheme(aSt, "Color", "ElementStroke")

                        aBtn.MouseButton1Click:Connect(function()
                            PulseClick(aBtn)
                            local list = GetSelectedList()
                            if #list == 0 then
                                Uranium:Notify({ Title = title, Content = "Select a player first.", Type = "Warning", Duration = 2 })
                                return
                            end
                            if act.Callback then
                                task.spawn(act.Callback, multi and list or list[1], list)
                            end
                        end)
                    end
                end

                if showDistance then
                    task.spawn(function()
                        while not Window._Unloaded and wrap.Parent do
                            task.wait(0.5)
                            if isVisible and Page.Visible and MainFrame.Visible then
                                local myChar = LocalPlayer and LocalPlayer.Character
                                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                                if myRoot then
                                    local myPos = myRoot.Position
                                    for _, node in pairs(playerNodes) do
                                        if node.DistLbl and node.Row.Visible then
                                            local c = node.Player.Character
                                            local r = c and c:FindFirstChild("HumanoidRootPart")
                                            if r then
                                                node.DistLbl.Text = string.format("%dm", math.floor((r.Position - myPos).Magnitude + 0.5))
                                            else
                                                node.DistLbl.Text = "--"
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end)
                end

                function PlayerListObj:GetValue()
                    return selected
                end

                function PlayerListObj:GetSelectedPlayers()
                    return GetSelectedList()
                end

                function PlayerListObj:SetValue(val, silent)
                    if multi and type(val) == "table" then
                        selected = {}
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                selected[v] = true
                            elseif v == true then
                                selected[k] = true
                            end
                        end
                    else
                        selected = val
                    end
                    PlayerListObj.Value = selected
                    for _, n in pairs(playerNodes) do
                        PaintNode(n)
                    end
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, selected) end)
                    end
                end

                function PlayerListObj:Refresh()
                    for _, plr in ipairs(Players:GetPlayers()) do
                        AddPlayerRow(plr)
                    end
                    ApplyFilter()
                end

                pSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
                    searchQuery = pSearchBox.Text or ""
                    ApplyFilter()
                end)

                PlayerListObj._Connections:Add(Track(Players.PlayerAdded:Connect(AddPlayerRow)))
                PlayerListObj._Connections:Add(Track(Players.PlayerRemoving:Connect(RemovePlayerRow)))

                Uranium:_BindThemeCallback(wrap, function()
                    for _, n in pairs(playerNodes) do
                        PaintNode(n)
                    end
                end)

                for _, plr in ipairs(Players:GetPlayers()) do
                    AddPlayerRow(plr)
                end

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = PlayerListObj
                end
                RegisterItem(wrap, title .. " players list target", PlayerListObj, { Flag = cfg.Flag, Title = title, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return PlayerListObj
            end

            -- ================================================================
            -- CONTROL: BUTTON
            -- ================================================================
            function Section:AddButton(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Button"
                local style = cfg.Style or "Secondary"
                local callback = cfg.Callback

                local function GetBtnPalette(T)
                    if style == "Primary" then
                        return T.Accent, BlendColor(T.Accent, Color3.fromRGB(255, 255, 255), 0.14), GetContrastColor(T.Accent), T.Accent
                    elseif style == "Danger" then
                        return Color3.fromRGB(58, 26, 26), Color3.fromRGB(78, 32, 32), Color3.fromRGB(252, 165, 165), Color3.fromRGB(110, 44, 44)
                    end
                    return T.ElementBg, T.ElementHover, T.TextPrimary, T.ElementStroke
                end

                local baseBg, hoverBg, textCol, strokeCol = GetBtnPalette(Uranium.Theme)

                local btn = Create("TextButton", {
                    Name = "Button_" .. title,
                    BackgroundColor3 = baseBg,
                    Size = UDim2.new(1, 0, 0, 36),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(btn, 9)
                local btnStroke = AddStroke(btn, strokeCol, 1, style == "Primary" and 0.4 or 0.35)

                local contentRow = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 9,
                    Parent = btn,
                }, {
                    Create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        HorizontalAlignment = Enum.HorizontalAlignment.Center,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        Padding = UDim.new(0, 7),
                    }),
                })

                local icon
                if cfg.Icon then
                    icon = Create("ImageLabel", {
                        BackgroundTransparency = 1,
                        Size = UDim2.fromOffset(15, 15),
                        ZIndex = 10,
                        Parent = contentRow,
                    })
                    ApplyIcon(icon, cfg.Icon, textCol)
                end

                local lbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = title,
                    TextColor3 = textCol,
                    TextSize = 13,
                    ZIndex = 10,
                    Parent = contentRow,
                })

                Uranium:_BindThemeCallback(btn, function(T)
                    baseBg, hoverBg, textCol, strokeCol = GetBtnPalette(T)
                    btn.BackgroundColor3 = baseBg
                    btnStroke.Color = strokeCol
                    lbl.TextColor3 = textCol
                    if icon then icon.ImageColor3 = textCol end
                end)

                btn.MouseEnter:Connect(function()
                    Tween(btn, 0.14, { BackgroundColor3 = hoverBg })
                end)
                btn.MouseLeave:Connect(function()
                    Tween(btn, 0.14, { BackgroundColor3 = baseBg })
                end)
                local lastClick = 0
                local clickDelay = math.clamp(tonumber(cfg.DoubleClickTime) or 0.28, 0.12, 0.8)
                btn.MouseButton1Click:Connect(function()
                    PulseClick(btn)
                    Tween(btn, 0.08, { BackgroundTransparency = 0.2 })
                    task.delay(0.09, function()
                        if btn and btn.Parent then
                            Tween(btn, 0.12, { BackgroundTransparency = 0 })
                        end
                    end)
                    if cfg.DoubleClick == true then
                        local now = os.clock()
                        if now - lastClick <= clickDelay then
                            lastClick = 0
                            if callback then task.spawn(function() Uranium:SafeCallback("Control", callback) end) end
                        else
                            lastClick = now
                        end
                    elseif callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback) end)
                    end
                end)
                btn.Active = cfg.Disabled ~= true
                btn.Selectable = cfg.Disabled ~= true
                btn.Visible = cfg.Visible ~= false

                RegisterItem(btn, title)
                return btn
            end

            -- ================================================================
            -- CONTROL: INPUT / TEXTBOX
            -- ================================================================
            function Section:AddInput(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Input"
                local placeholder = cfg.Placeholder or "Type here..."
                local numeric = cfg.Numeric == true
                local finished = cfg.Finished == true
                local value = tostring(cfg.Default or "")
                local callback = cfg.Callback
                local maxLength = tonumber(cfg.MaxLength or cfg.MaxCharacters)
                if maxLength then maxLength = math.max(0, math.floor(maxLength)) end

                -- Count UTF-8 code points without relying on executor-specific
                -- utf8.offset behavior. The returned substring always ends at a
                -- character boundary, including for multi-byte input.
                local function LimitInputText(text)
                    text = tostring(text or "")
                    if maxLength == nil then return text end
                    if maxLength <= 0 then return "" end

                    local characterCount = 0
                    local byteIndex = 1
                    while byteIndex <= #text do
                        local firstByte = string.byte(text, byteIndex)
                        local characterBytes = 1
                        if firstByte and firstByte >= 0xF0 and firstByte <= 0xF4 then
                            characterBytes = 4
                        elseif firstByte and firstByte >= 0xE0 and firstByte <= 0xEF then
                            characterBytes = 3
                        elseif firstByte and firstByte >= 0xC2 and firstByte <= 0xDF then
                            characterBytes = 2
                        end

                        characterCount += 1
                        if characterCount > maxLength then
                            return string.sub(text, 1, byteIndex - 1)
                        end
                        byteIndex += characterBytes
                    end
                    return text
                end

                -- Normalize the default before creating any UI or registering state.
                value = LimitInputText(value)
                local validationRules = table.clone(cfg.Validation or {})
                if cfg.AllowEmpty == false then validationRules.Required = true end
                if numeric then
                    validationRules.Numeric = true
                    if validationRules.Min == nil then validationRules.Min = cfg.Min end
                    if validationRules.Max == nil then validationRules.Max = cfg.Max end
                end

                local row = Create("Frame", {
                    Name = "Input_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 40),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(row, 9)
                local rowStroke = AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(row, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(rowStroke, "Color", "ElementStroke")

                local iTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.45, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 9,
                    Parent = row,
                })
                Uranium:_BindTheme(iTitle, "TextColor3", "TextPrimary")

                local field = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(0.45, 0, 0.5, -13),
                    Size = UDim2.new(0.55, -10, 0, 26),
                    ZIndex = 9,
                    Parent = row,
                })
                AddCorner(field, 7)
                local fieldStroke = AddStroke(field, Uranium.Theme.ElementStroke, 1)
                Uranium:_BindTheme(field, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(fieldStroke, "Color", "ElementStroke")

                local box = Create("TextBox", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(8, 0),
                    Size = UDim2.new(1, -16, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    PlaceholderText = placeholder,
                    PlaceholderColor3 = Uranium.Theme.TextMuted,
                    Text = tostring(value),
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ClearTextOnFocus = cfg.ClearTextOnFocus == true,
                    ZIndex = 10,
                    Parent = field,
                })
                Uranium:_BindTheme(box, "TextColor3", "TextPrimary")

                local InputObj = { Type = "Input", Value = value, MaxLength = maxLength }
                local programmaticInputUpdate = false

                -- The default was normalized before the TextBox was created.
                -- Keep the object value synchronized with the same rule thereafter.
                function InputObj:SetValue(v, silent)
                    value = LimitInputText(v or "")
                    InputObj.Value = value
                    programmaticInputUpdate = true
                    box.Text = value
                    programmaticInputUpdate = false
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, value) end)
                    end
                end

                function InputObj:GetValue()
                    local normalized = LimitInputText(value)
                    if normalized ~= value then
                        value = normalized
                        InputObj.Value = normalized
                        programmaticInputUpdate = true
                        box.Text = normalized
                        programmaticInputUpdate = false
                    end
                    return value
                end
                function InputObj:Validate()
                    local ok, message = Uranium.Validation.Validate(value, validationRules)
                    if ok and type(cfg.VerifyValue) == "function" then
                        local verifyOk, accepted, reason = pcall(cfg.VerifyValue, value)
                        ok = verifyOk and accepted ~= false
                        if not ok then
                            message = tostring(reason or (verifyOk and "Value was rejected" or accepted))
                        end
                    end
                    self.ValidationMessage = ok and nil or message
                    fieldStroke.Color = ok and Uranium.Theme.ElementStroke or Uranium.Theme.Negative
                    if not ok and cfg.OnValidationFailed then
                        Uranium:SafeCallback("Input.Validation:" .. title, cfg.OnValidationFailed, value, message)
                    end
                    return ok, message
                end

                box.Focused:Connect(function()
                    Tween(fieldStroke, 0.14, { Color = Uranium.Theme.Accent })
                end)

                box.FocusLost:Connect(function(enterPressed)
                    Tween(fieldStroke, 0.14, { Color = Uranium.Theme.ElementStroke })
                    local txt = LimitInputText(box.Text)
                    if txt ~= box.Text then box.Text = txt end
                    if numeric then
                        txt = txt:gsub("[^%d%.%-]", "")
                        box.Text = txt
                    end
                    local previous = value
                    value = txt
                    InputObj.Value = value
                    if not ValuesEqual(previous, value) then InputObj:NotifyChanged(value, previous) end
                    local valid = InputObj:Validate()
                    if valid and callback and (not finished or enterPressed) then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, value) end)
                    end
                end)

                if not finished then
                    box:GetPropertyChangedSignal("Text"):Connect(function()
                        if programmaticInputUpdate then return end
                        local txt = LimitInputText(box.Text)
                        if txt ~= box.Text then
                            programmaticInputUpdate = true
                            box.Text = txt
                            programmaticInputUpdate = false
                        end
                        if numeric then
                            local clean = txt:gsub("[^%d%.%-]", "")
                            if clean ~= txt then
                                box.Text = clean
                                return
                            end
                        end
                        local previous = value
                        value = txt
                        InputObj.Value = value
                        if not ValuesEqual(previous, value) then InputObj:NotifyChanged(value, previous) end
                        local valid = InputObj:Validate()
                        if valid and callback then task.spawn(function() Uranium:SafeCallback("Control", callback, value) end) end
                    end)
                end

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = InputObj
                end
                RegisterItem(row, title .. " " .. placeholder, InputObj, { Flag = cfg.Flag, Title = title, _TitleLabel = iTitle, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return InputObj
            end


            -- ================================================================
            -- CONTROL: MULTILINE TEXT AREA
            -- ================================================================
            function Section:AddTextArea(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Text Area"
                local value = tostring(cfg.Default or "")
                local maxCharacters = math.max(0, tonumber(cfg.MaxCharacters) or 0)
                local callback = cfg.Callback
                local finished = cfg.Finished == true
                local validationRules = table.clone(cfg.Validation or {})
                if maxCharacters > 0 and validationRules.MaxLength == nil then validationRules.MaxLength = maxCharacters end

                local wrap = Create("Frame", {
                    Name = "TextArea_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 116), ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")

                local titleLabel = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 7),
                    Size = UDim2.new(1, -24, 0, 16), FontFace = Uranium.Fonts.Medium,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                })
                Uranium:_BindTheme(titleLabel, "TextColor3", "TextPrimary")
                local descriptionLabel
                if cfg.Description then
                    descriptionLabel = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 25),
                        Size = UDim2.new(1, -24, 0, 13), FontFace = Uranium.Fonts.Regular,
                        Text = tostring(cfg.Description), TextColor3 = Uranium.Theme.TextMuted,
                        TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 9, Parent = wrap,
                    })
                    Uranium:_BindTheme(descriptionLabel, "TextColor3", "TextMuted")
                end

                local box = Create("TextBox", {
                    BackgroundColor3 = Uranium.Theme.InputBg, BackgroundTransparency = 0,
                    Position = UDim2.fromOffset(10, cfg.Description and 43 or 29), Size = UDim2.new(1, -20, 0, cfg.Description and 54 or 68),
                    FontFace = Uranium.Fonts.Regular, Text = value, PlaceholderText = cfg.Placeholder or "Type here...",
                    TextColor3 = Uranium.Theme.TextPrimary, PlaceholderColor3 = Uranium.Theme.TextMuted,
                    TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                    TextYAlignment = Enum.TextYAlignment.Top, ClearTextOnFocus = false,
                    MultiLine = true, ZIndex = 9, Parent = wrap,
                })
                AddCorner(box, 7)
                Uranium:_BindTheme(box, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(box, "TextColor3", "TextPrimary")

                local counter = Create("TextLabel", {
                    BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
                    Position = UDim2.new(1, -12, 1, -4), Size = UDim2.fromOffset(90, 12),
                    FontFace = Uranium.Fonts.Regular, Text = tostring(#value) .. (maxCharacters > 0 and ("/" .. maxCharacters) or ""),
                    TextColor3 = Uranium.Theme.TextMuted, TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 10,
                    Visible = cfg.CharacterCounter == true, Parent = wrap,
                })
                local obj = { Type = "TextArea", Value = value }
                local programmaticUpdate = false
                function obj:SetValue(nextValue, silent)
                    if self._Destroyed then return false end
                    local text = tostring(nextValue or "")
                    if maxCharacters > 0 then text = string.sub(text, 1, maxCharacters) end
                    value, obj.Value = text, text
                    programmaticUpdate = true
                    box.Text = text
                    programmaticUpdate = false
                    counter.Text = tostring(#text) .. (maxCharacters > 0 and ("/" .. maxCharacters) or "")
                    if not silent and callback then Uranium:SafeCallback("TextArea:" .. title, callback, text) end
                    return true
                end
                function obj:GetValue() return value end
                function obj:Validate()
                    local ok, message = Uranium.Validation.Validate(value, validationRules)
                    self.ValidationMessage = ok and nil or message
                    stroke.Color = ok and Uranium.Theme.ElementStroke or Uranium.Theme.Negative
                    if not ok and cfg.OnValidationFailed then
                        Uranium:SafeCallback("TextArea.Validation:" .. title, cfg.OnValidationFailed, value, message)
                    end
                    return ok, message
                end
                box:GetPropertyChangedSignal("Text"):Connect(function()
                    if programmaticUpdate then return end
                    if maxCharacters > 0 and #box.Text > maxCharacters then
                        box.Text = string.sub(box.Text, 1, maxCharacters)
                        return
                    end
                    local previous = value
                    value, obj.Value = box.Text, box.Text
                    if not ValuesEqual(previous, value) then obj:NotifyChanged(value, previous) end
                    counter.Text = tostring(#value) .. (maxCharacters > 0 and ("/" .. maxCharacters) or "")
                    if callback and not finished then Uranium:SafeCallback("TextArea:" .. title, callback, value) end
                end)
                box.FocusLost:Connect(function(enterPressed)
                    local valid = obj:Validate()
                    if valid and callback and (not finished or enterPressed) then Uranium:SafeCallback("TextArea:" .. title, callback, value) end
                end)
                RegisterItem(wrap, title .. " " .. (cfg.Placeholder or ""), obj, { Flag = cfg.Flag, Title = title, Description = cfg.Description, _TitleLabel = titleLabel, _DescriptionLabel = descriptionLabel, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return obj
            end

            -- ================================================================
            -- CONTROL: NUMERIC INPUT / STEPPER
            -- ================================================================
            function Section:AddNumericInput(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Number"
                local minimum = tonumber(cfg.Min) or 0
                local maximum = math.max(tonumber(cfg.Max) or 100, minimum)
                local step = math.abs(tonumber(cfg.Step) or 1)
                local decimals = math.clamp(tonumber(cfg.Decimals) or 0, 0, 6)
                local suffix = tostring(cfg.Suffix or "")
                local value = math.clamp(tonumber(cfg.Default) or minimum, minimum, maximum)
                local callback = cfg.Callback
                local factor = 10 ^ decimals
                local function normalize(v)
                    return math.clamp(math.floor((tonumber(v) * factor) + 0.5) / factor, minimum, maximum)
                end
                value = normalize(value)

                local row = Create("Frame", {
                    Name = "NumericInput_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 42), ZIndex = 8, Parent = body,
                })
                AddCorner(row, 9)
                local stroke = AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(row, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local titleLabel = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.45, -12, 1, 0), FontFace = Uranium.Fonts.Medium,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = row,
                })
                Uranium:_BindTheme(titleLabel, "TextColor3", "TextPrimary")
                local field = Create("TextBox", {
                    BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.new(0.48, 0, 0.5, -13),
                    Size = UDim2.new(0.34, -4, 0, 26), FontFace = Uranium.Fonts.Regular,
                    Text = tostring(value) .. suffix, TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12, ClearTextOnFocus = false, ZIndex = 9, Parent = row,
                })
                AddCorner(field, 7)
                Uranium:_BindTheme(field, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(field, "TextColor3", "TextPrimary")
                local minus = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.new(1, -54, 0.5, -13),
                    Size = UDim2.fromOffset(24, 26), Text = "-", FontFace = Uranium.Fonts.Bold,
                    TextColor3 = Uranium.Theme.TextPrimary, TextSize = 15, ZIndex = 9, Parent = row,
                })
                local plus = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.new(1, -26, 0.5, -13),
                    Size = UDim2.fromOffset(24, 26), Text = "+", FontFace = Uranium.Fonts.Bold,
                    TextColor3 = Uranium.Theme.TextPrimary, TextSize = 15, ZIndex = 9, Parent = row,
                })
                AddCorner(minus, 6); AddCorner(plus, 6)
                Uranium:_BindTheme(minus, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(plus, "BackgroundColor3", "InputBg")
                local obj = { Type = "NumericInput", Value = value }
                function obj:SetValue(nextValue, silent)
                    local number = tonumber(nextValue)
                    if not number then return false end
                    value = normalize(number)
                    obj.Value = value
                    field.Text = tostring(value) .. suffix
                    if not silent and callback then Uranium:SafeCallback("NumericInput:" .. title, callback, value) end
                    return true
                end
                function obj:GetValue() return value end
                minus.MouseButton1Click:Connect(function() obj:SetValue(value - step) end)
                plus.MouseButton1Click:Connect(function() obj:SetValue(value + step) end)
                field.FocusLost:Connect(function()
                    local rawText = field.Text
                    if suffix ~= "" and string.sub(rawText, -#suffix) == suffix then
                        rawText = string.sub(rawText, 1, #rawText - #suffix)
                    end
                    local parsed = tonumber(rawText)
                    if parsed then obj:SetValue(parsed) else field.Text = tostring(value) .. suffix end
                end)
                RegisterItem(row, title, obj, { Flag = cfg.Flag, Title = title, _TitleLabel = titleLabel, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return obj
            end

            function Section:AddStepper(cfg)
                return self:AddNumericInput(cfg)
            end

            -- ================================================================
            -- CONTROL: IMAGE / IMAGE BUTTON
            -- ================================================================
            function Section:AddImage(cfg)
                cfg = cfg or {}
                local title = cfg.Title or ""
                local asset = tostring(cfg.Image or "")
                local height = math.clamp(tonumber(cfg.Height or cfg.Size) or 100, 32, 320)
                local buttonMode = cfg.Button == true or cfg.Callback ~= nil
                local image = Create("ImageButton", {
                    Name = "Image_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.25, Size = UDim2.new(1, 0, 0, height),
                    Image = asset, ScaleType = Enum.ScaleType.Fit, AutoButtonColor = false,
                    ZIndex = 8, Parent = body,
                })
                AddCorner(image, tonumber(cfg.CornerRadius) or 9)
                Uranium:_BindTheme(image, "BackgroundColor3", "ElementBg")
                if cfg.AspectRatio then
                    local ratio = tonumber(cfg.AspectRatio)
                    if ratio and ratio > 0 then
                        Create("UIAspectRatioConstraint", {
                            AspectRatio = ratio,
                            DominantAxis = Enum.DominantAxis.Width,
                            Parent = image,
                        })
                    end
                end
                if cfg.HoverEffect then
                    image.MouseEnter:Connect(function()
                        Tween(image, 0.14, { BackgroundTransparency = 0.08 })
                    end)
                    image.MouseLeave:Connect(function()
                        Tween(image, 0.14, { BackgroundTransparency = 0.25 })
                    end)
                end
                local obj = { Type = buttonMode and "ImageButton" or "Image", Value = asset }
                function obj:SetImage(nextImage)
                    asset = tostring(nextImage or "")
                    obj.Value = asset
                    image.Image = asset
                end
                function obj:GetImage() return asset end
                if buttonMode then
                    image.MouseButton1Click:Connect(function()
                        if cfg.Callback then Uranium:SafeCallback("ImageButton:" .. title, cfg.Callback) end
                    end)
                end
                RegisterItem(image, title, obj, { Title = title, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return obj
            end

            -- ================================================================
            -- CONTROL: COLLAPSIBLE SECTION
            -- ================================================================
            function Section:AddCollapsible(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Collapsible"
                local expanded = cfg.DefaultExpanded ~= false
                local wrap = Create("Frame", {
                    Name = "Collapsible_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true,
                    ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local header = Create("TextButton", {
                    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38),
                    Text = "", AutoButtonColor = false, ZIndex = 9, Parent = wrap,
                })
                local titleOffset = 12
                if cfg.Icon then
                    local iconImage = Create("ImageLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 11),
                        Size = UDim2.fromOffset(16, 16), ZIndex = 10, Parent = header,
                    })
                    ApplyIcon(iconImage, cfg.Icon, Uranium.Theme.Accent)
                    Uranium:_BindTheme(iconImage, "ImageColor3", "Accent")
                    titleOffset = 36
                end
                local label = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(titleOffset, 0),
                    Size = UDim2.new(1, -titleOffset - 32, 1, 0), FontFace = Uranium.Fonts.Medium,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10, Parent = header,
                })
                Uranium:_BindTheme(label, "TextColor3", "TextPrimary")
                local chevron = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.new(1, -30, 0, 0),
                    Size = UDim2.fromOffset(20, 38), FontFace = Uranium.Fonts.Bold,
                    Text = expanded and "−" or "+", TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 16, ZIndex = 10, Parent = header,
                })
                local content = Create("Frame", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 38),
                    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    Visible = expanded, ZIndex = 9, Parent = wrap,
                }, {
                    Create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12) }),
                    Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
                })
                local obj = { Type = "Collapsible", Expanded = expanded, Content = content }
                function obj:SetExpanded(state)
                    expanded = state == true
                    obj.Expanded = expanded
                    content.Visible = expanded
                    chevron.Text = expanded and "−" or "+"
                    task.defer(SyncColumnsHeight)
                end
                function obj:AddLabel(text)
                    local labelObj = Create("TextLabel", {
                        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                        AutomaticSize = Enum.AutomaticSize.Y, FontFace = Uranium.Fonts.Regular,
                        Text = tostring(text or ""), TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 10, Parent = content,
                    })
                    Uranium:_BindTheme(labelObj, "TextColor3", "TextSecondary")
                    return { SetText = function(_, value) labelObj.Text = tostring(value or "") end, Destroy = function() labelObj:Destroy() end }
                end
                function obj:AddButton(buttonCfg)
                    buttonCfg = buttonCfg or {}
                    local button = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg, Size = UDim2.new(1, 0, 0, 32),
                        Text = tostring(buttonCfg.Title or "Button"), FontFace = Uranium.Fonts.Medium,
                        TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12, ZIndex = 10, Parent = content,
                    })
                    AddCorner(button, 7)
                    Uranium:_BindTheme(button, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(button, "TextColor3", "TextPrimary")
                    button.MouseButton1Click:Connect(function()
                        if buttonCfg.Callback then Uranium:SafeCallback("CollapsibleButton", buttonCfg.Callback) end
                    end)
                    return {
                        _Frame = button,
                        Destroy = function() button:Destroy() end,
                        SetTitle = function(_, v) button.Text = tostring(v) end,
                        SetDisabled = function(_, state)
                            local disabled = state == true
                            button.Active = not disabled
                            button.Selectable = not disabled
                            button.AutoButtonColor = not disabled
                            return true
                        end,
                    }
                end
                header.MouseButton1Click:Connect(function() obj:SetExpanded(not expanded) end)
                obj:SetExpanded(expanded)
                local registered = RegisterItem(wrap, title, obj, { Title = title, _TitleLabel = label, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                obj._RegisteredItem = registered
                if AttachNestedBuilders then AttachNestedBuilders(obj, content, obj) end
                return obj
            end

            -- ================================================================
            -- CONTROL: SCRIPT GROUPBOX / TABBOX
            -- ================================================================
            function Section:AddGroupbox(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Options"
                local wrap = Create("Frame", {
                    Name = "Groupbox_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.62, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true,
                    ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local heading = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8),
                    Size = UDim2.new(1, -24, 0, 18), FontFace = Uranium.Fonts.Bold,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                })
                Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                local content = Create("Frame", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 32),
                    Size = UDim2.new(1, -18, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 9, Parent = wrap,
                }, {
                    Create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
                    Create("UIPadding", { PaddingBottom = UDim.new(0, 10) }),
                })
                local group = {
                    Type = "Groupbox", _Frame = wrap, _Content = content,
                    _Children = {}, _Section = Section, _Window = Window,
                }
                function group:_AppendSearch(text)
                    if self._RegisteredItem then
                        self._RegisteredItem.SearchText = self._RegisteredItem.SearchText .. " " .. string.lower(tostring(text or ""))
                    end
                end
                function group:AddLabel(text)
                    local label = Create("TextLabel", {
                        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                        AutomaticSize = Enum.AutomaticSize.Y, FontFace = Uranium.Fonts.Regular,
                        Text = tostring(text or ""), TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 10, Parent = self._Content,
                    })
                    Uranium:_BindTheme(label, "TextColor3", "TextSecondary")
                    local obj = { Type = "Label", Value = label.Text }
                    function obj:SetText(nextText) label.Text = tostring(nextText or ""); obj.Value = label.Text end
                    function obj:GetText() return label.Text end
                    RegisterItem(label, label.Text, obj, { Title = label.Text, _TitleLabel = label })
                    table.insert(self._Children, obj)
                    self:_AppendSearch(label.Text)
                    return obj
                end
                function group:AddButton(buttonCfg)
                    buttonCfg = buttonCfg or {}
                    local button = Create("TextButton", {
                        BackgroundColor3 = buttonCfg.Style == "Primary" and Uranium.Theme.AccentDark or Uranium.Theme.InputBg,
                        Size = UDim2.new(1, 0, 0, 31), Text = tostring(buttonCfg.Title or "Button"),
                        FontFace = Uranium.Fonts.Medium,
                        TextColor3 = buttonCfg.Style == "Primary" and Uranium.Theme.Accent or Uranium.Theme.TextPrimary,
                        TextSize = 11, ZIndex = 10, Parent = self._Content,
                    })
                    AddCorner(button, 7)
                    local obj = { Type = "Button", Value = button.Text }
                    function obj:SetTitle(nextTitle) button.Text = tostring(nextTitle or ""); obj.Value = button.Text end
                    button.MouseButton1Click:Connect(function()
                        if buttonCfg.Callback then Uranium:SafeCallback("GroupboxButton:" .. tostring(buttonCfg.Title), buttonCfg.Callback) end
                    end)
                    RegisterItem(button, buttonCfg.Title or "Button", obj, { Title = buttonCfg.Title or "Button", _TitleLabel = button, Tooltip = buttonCfg.Tooltip })
                    table.insert(self._Children, obj)
                    self:_AppendSearch(buttonCfg.Title or "Button")
                    return obj
                end
                function group:AddToggle(toggleCfg)
                    toggleCfg = toggleCfg or {}
                    local itemTitle = toggleCfg.Title or "Toggle"
                    local state = toggleCfg.Default == true
                    local row = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg, BackgroundTransparency = 0.1,
                        Size = UDim2.new(1, 0, 0, 32), Text = "", AutoButtonColor = false,
                        ZIndex = 10, Parent = self._Content,
                    })
                    AddCorner(row, 7)
                    local label = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 0),
                        Size = UDim2.new(1, -64, 1, 0), Text = itemTitle,
                        FontFace = Uranium.Fonts.Medium, TextColor3 = Uranium.Theme.TextPrimary,
                        TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11, Parent = row,
                    })
                    local stateLabel = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.new(1, -54, 0, 0),
                        Size = UDim2.fromOffset(46, 32), Text = state and "ON" or "OFF",
                        FontFace = Uranium.Fonts.Bold, TextColor3 = state and Uranium.Theme.Accent or Uranium.Theme.TextMuted,
                        TextSize = 10, ZIndex = 11, Parent = row,
                    })
                    Uranium:_BindTheme(label, "TextColor3", "TextPrimary")
                    Uranium:_BindThemeCallback(stateLabel, function(T)
                        stateLabel.TextColor3 = state and T.Accent or T.TextMuted
                    end)
                    local obj = { Type = "Toggle", Value = state }
                    function obj:SetValue(nextState, silent)
                        if self._Destroyed then return false end
                        local previous = state
                        state, obj.Value = nextState == true, nextState == true
                        stateLabel.Text = state and "ON" or "OFF"
                        stateLabel.TextColor3 = state and Uranium.Theme.Accent or Uranium.Theme.TextMuted
                        if not silent and toggleCfg.Callback then Uranium:SafeCallback("GroupboxToggle:" .. itemTitle, toggleCfg.Callback, state) end
                        return previous ~= state
                    end
                    function obj:GetValue() return state end
                    row.MouseButton1Click:Connect(function() obj:SetValue(not state) end)
                    RegisterItem(row, itemTitle, obj, {
                        Flag = toggleCfg.Flag, Title = itemTitle, _TitleLabel = label,
                        Tooltip = toggleCfg.Tooltip, Dependency = toggleCfg.Dependency, DependencyOptions = toggleCfg.DependencyOptions,
                    })
                    table.insert(self._Children, obj)
                    self:_AppendSearch(itemTitle)
                    return obj
                end
                function group:AddInput(inputCfg)
                    inputCfg = inputCfg or {}
                    local itemTitle = inputCfg.Title or "Input"
                    local row = Create("Frame", {
                        BackgroundColor3 = Uranium.Theme.InputBg, BackgroundTransparency = 0.1,
                        Size = UDim2.new(1, 0, 0, 34), ZIndex = 10, Parent = self._Content,
                    })
                    AddCorner(row, 7)
                    local label = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0),
                        Size = UDim2.new(0.38, -8, 1, 0), Text = itemTitle,
                        FontFace = Uranium.Fonts.Medium, TextColor3 = Uranium.Theme.TextPrimary,
                        TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11, Parent = row,
                    })
                    local input = Create("TextBox", {
                        BackgroundTransparency = 1, Position = UDim2.new(0.38, 0, 0, 0),
                        Size = UDim2.new(0.62, -8, 1, 0), Text = tostring(inputCfg.Default or ""),
                        PlaceholderText = inputCfg.Placeholder or "Enter value",
                        FontFace = Uranium.Fonts.Regular, TextColor3 = Uranium.Theme.TextPrimary,
                        PlaceholderColor3 = Uranium.Theme.TextMuted, TextSize = 10,
                        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 11, Parent = row,
                    })
                    Uranium:_BindTheme(label, "TextColor3", "TextPrimary")
                    Uranium:_BindTheme(input, "TextColor3", "TextPrimary")
                    local value = input.Text
                    local updating = false
                    local obj = { Type = "Input", Value = value }
                    function obj:SetValue(nextValue, silent)
                        value, obj.Value = tostring(nextValue or ""), tostring(nextValue or "")
                        updating = true; input.Text = value; updating = false
                        if not silent and inputCfg.Callback then Uranium:SafeCallback("GroupboxInput:" .. itemTitle, inputCfg.Callback, value) end
                    end
                    function obj:GetValue() return value end
                    input:GetPropertyChangedSignal("Text"):Connect(function()
                        if updating then return end
                        local previous = value
                        value, obj.Value = input.Text, input.Text
                        if previous ~= value then obj:NotifyChanged(value, previous) end
                        if inputCfg.Callback then Uranium:SafeCallback("GroupboxInput:" .. itemTitle, inputCfg.Callback, value) end
                    end)
                    RegisterItem(row, itemTitle .. " " .. (inputCfg.Placeholder or ""), obj, {
                        Flag = inputCfg.Flag, Title = itemTitle, _TitleLabel = label, Tooltip = inputCfg.Tooltip, Dependency = inputCfg.Dependency, DependencyOptions = inputCfg.DependencyOptions, ContextMenu = inputCfg.ContextMenu,
                    })
                    table.insert(self._Children, obj)
                    self:_AppendSearch(itemTitle .. " " .. (inputCfg.Placeholder or ""))
                    return obj
                end
                function group:AddDropdown(dropCfg)
                    dropCfg = dropCfg or {}
                    local itemTitle = dropCfg.Title or "Dropdown"
                    local options = dropCfg.Values or dropCfg.Options or {}
                    local selected = dropCfg.Default or options[1]
                    local function optionValue(option) return type(option) == "table" and (option.Value ~= nil and option.Value or option.Name) or option end
                    local function optionTitle(option) return type(option) == "table" and (option.Title or option.Label or option.Name or tostring(option.Value)) or tostring(option) end
                    local button = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg, Size = UDim2.new(1, 0, 0, 32),
                        Text = itemTitle .. ": " .. tostring(selected or "None"),
                        FontFace = Uranium.Fonts.Medium, TextColor3 = Uranium.Theme.TextPrimary,
                        TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 10, Parent = self._Content,
                    })
                    AddCorner(button, 7)
                    Uranium:_BindTheme(button, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(button, "TextColor3", "TextPrimary")
                    local obj = { Type = "Dropdown", Value = selected, Values = options }
                    function obj:SetValue(nextValue, silent)
                        local found = false
                        for _, option in ipairs(options) do if optionValue(option) == nextValue then found = true break end end
                        if not found then return false end
                        local previous = selected
                        selected, obj.Value = nextValue, nextValue
                        local labelText = tostring(nextValue)
                        for _, option in ipairs(options) do if optionValue(option) == nextValue then labelText = optionTitle(option) break end end
                        button.Text = itemTitle .. ": " .. labelText
                        if not silent and dropCfg.Callback then Uranium:SafeCallback("GroupboxDropdown:" .. itemTitle, dropCfg.Callback, selected) end
                        return previous ~= selected
                    end
                    function obj:GetValue() return selected end
                    button.MouseButton1Click:Connect(function()
                        local menu = {}
                        for _, option in ipairs(options) do
                            local optionVal, optionText = optionValue(option), optionTitle(option)
                            table.insert(menu, {
                                Title = optionText,
                                Callback = function() obj:SetValue(optionVal) end,
                            })
                        end
                        if #menu > 0 then
                            Window:ShowContextMenu(menu, Vector2.new(button.AbsolutePosition.X, button.AbsolutePosition.Y + button.AbsoluteSize.Y))
                        end
                    end)
                    RegisterItem(button, itemTitle, obj, { Flag = dropCfg.Flag, Title = itemTitle, Tooltip = dropCfg.Tooltip, Dependency = dropCfg.Dependency, DependencyOptions = dropCfg.DependencyOptions, ContextMenu = dropCfg.ContextMenu })
                    table.insert(self._Children, obj)
                    self:_AppendSearch(itemTitle)
                    return obj
                end
                local registered = RegisterItem(wrap, title, group, { Title = title, _TitleLabel = heading, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                local baseDestroy = group.Destroy
                function group:Destroy()
                    for index = #self._Children, 1, -1 do
                        local child = self._Children[index]
                        if child and child.Destroy then pcall(function() child:Destroy() end) end
                    end
                    table.clear(self._Children)
                    baseDestroy(self)
                end
                group._RegisteredItem = registered
                group._ManagesChildren = true
                if AttachNestedBuilders then AttachNestedBuilders(group, content, group) end
                return group
            end

            function Section:AddTabbox(cfg)
                local group = Section:AddGroupbox(cfg or { Title = "Options" })
                group.Type = "Tabbox"
                group._Tabs = {}
                local tabBar = Create("Frame", {
                    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28),
                    ZIndex = 10, Parent = group._Content,
                }, {
                    Create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
                })
                tabBar.LayoutOrder = 0
                group._TabBar = tabBar
                function group:AddTab(tabName)
                    tabName = tostring(tabName or ("Tab " .. tostring(#self._Tabs + 1)))
                    local button = Create("TextButton", {
                        BackgroundColor3 = Uranium.Theme.InputBg, Size = UDim2.new(1 / math.max(#self._Tabs + 2, 2), -3, 1, 0),
                        Text = tabName, FontFace = Uranium.Fonts.Medium, TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 10, LayoutOrder = #self._Tabs + 1, ZIndex = 11, Parent = tabBar,
                    })
                    AddCorner(button, 6)
                    local pane = Create("Frame", {
                        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                        AutomaticSize = Enum.AutomaticSize.Y, Visible = false, LayoutOrder = #self._Tabs + 1,
                        ZIndex = 10, Parent = self._Content,
                    }, {
                        Create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
                    })
                    local proxy = {
                        _Content = pane, _Children = self._Children,
                        _Section = self._Section, _Window = self._Window,
                        AddLabel = self.AddLabel, AddButton = self.AddButton,
                        AddToggle = self.AddToggle, AddInput = self.AddInput, AddDropdown = self.AddDropdown,
                        _AppendSearch = self._AppendSearch,
                    }
                    function proxy:Select()
                        for _, other in ipairs(group._Tabs) do
                            other.Pane.Visible = other == self
                            other.Button.BackgroundColor3 = other == self and Uranium.Theme.AccentDark or Uranium.Theme.InputBg
                            other.Button.TextColor3 = other == self and Uranium.Theme.Accent or Uranium.Theme.TextSecondary
                        end
                        group._ActiveTab = self
                    end
                    proxy.Button, proxy.Pane = button, pane
                    proxy._RegisteredItem = group._RegisteredItem
                    proxy._ParentContainer = group
                    proxy._ManagesChildren = true
                    if AttachNestedBuilders then AttachNestedBuilders(proxy, pane, group) end
                    button.MouseButton1Click:Connect(function() proxy:Select() end)
                    table.insert(self._Tabs, proxy)
                    local tabCount = #self._Tabs
                    for _, existingTab in ipairs(self._Tabs) do
                        existingTab.Button.Size = UDim2.new(1 / tabCount, -3, 1, 0)
                    end
                    if #self._Tabs == 1 then proxy:Select() end
                    return proxy
                end
                return group
            end

            -- ================================================================
            -- CONTROL: RADIO GROUP
            -- ================================================================
            function Section:AddRadioGroup(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Choose an option"
                local options = cfg.Options or cfg.Values or {}
                local callback = cfg.Callback
                local value = cfg.Default
                local horizontal = cfg.Layout == "Horizontal"
                local wrap = Create("Frame", {
                    Name = "RadioGroup_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local heading = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 7),
                    Size = UDim2.new(1, -24, 0, 18), FontFace = Uranium.Fonts.Medium,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                })
                Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                local holder = Create("Frame", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 30),
                    Size = UDim2.new(1, -20, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 9, Parent = wrap,
                }, {
                    Create("UIListLayout", {
                        FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
                        Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })
                local obj = { Type = "RadioGroup", Value = value, Options = options }
                local buttons = {}
                local function optionValue(option)
                    return type(option) == "table" and (option.Value ~= nil and option.Value or option.Name) or option
                end
                local function optionTitle(option)
                    return type(option) == "table" and (option.Title or option.Label or option.Name or tostring(option.Value)) or tostring(option)
                end
                local function render()
                    for _, entry in ipairs(buttons) do
                        local active = entry.Value == value
                        entry.Button.BackgroundColor3 = active and Uranium.Theme.AccentDark or Uranium.Theme.InputBg
                        entry.Button.TextColor3 = active and Uranium.Theme.Accent or Uranium.Theme.TextSecondary
                        entry.Button.BackgroundTransparency = active and 0.05 or 0.15
                    end
                end
                local function build()
                    for _, entry in ipairs(buttons) do if entry.Button.Parent then entry.Button:Destroy() end end
                    table.clear(buttons)
                    for index, option in ipairs(options) do
                        local v = optionValue(option)
                        local button = Create("TextButton", {
                            BackgroundColor3 = Uranium.Theme.InputBg, Size = horizontal and UDim2.new(1 / math.max(#options, 1), -5, 0, 30) or UDim2.new(1, 0, 0, 30),
                            Text = optionTitle(option), FontFace = Uranium.Fonts.Medium,
                            TextColor3 = Uranium.Theme.TextSecondary, TextSize = 11,
                            TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = index, ZIndex = 10, Parent = holder,
                        })
                        AddCorner(button, 7)
                        table.insert(buttons, { Button = button, Value = v })
                        button.MouseButton1Click:Connect(function() obj:SetValue(v) end)
                    end
                    render()
                end
                function obj:SetValue(nextValue, silent)
                    local found = false
                    for _, option in ipairs(options) do if optionValue(option) == nextValue then found = true break end end
                    if not found then return false end
                    local previous = value
                    value, obj.Value = nextValue, nextValue
                    render()
                    if not silent and callback then Uranium:SafeCallback("RadioGroup:" .. title, callback, value) end
                    return previous ~= value
                end
                function obj:GetValue() return value end
                function obj:SetOptions(nextOptions)
                    options = type(nextOptions) == "table" and nextOptions or {}
                    obj.Options = options
                    if value ~= nil then
                        local found = false
                        for _, option in ipairs(options) do if optionValue(option) == value then found = true break end end
                        if not found then value, obj.Value = nil, nil end
                    end
                    build()
                end
                build()
                Uranium:_BindThemeCallback(wrap, function() render() end)
                RegisterItem(wrap, title .. " " .. table.concat((function()
                    local result = {}
                    for _, option in ipairs(options) do table.insert(result, optionTitle(option)) end
                    return result
                end)(), " "), obj, { Flag = cfg.Flag, Title = title, _TitleLabel = heading, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return obj
            end

            -- ================================================================
            -- CONTROL: SEGMENTED CONTROL
            -- ================================================================
            function Section:AddSegmentedControl(cfg)
                cfg = cfg or {}
                local title = cfg.Title or ""
                local options = cfg.Options or cfg.Values or {}
                local callback = cfg.Callback
                local value = cfg.Default
                local row = Create("Frame", {
                    Name = "Segmented_" .. (title ~= "" and title or "Options"),
                    BackgroundColor3 = Uranium.Theme.InputBg, BackgroundTransparency = 0.15,
                    Size = UDim2.new(1, 0, 0, title ~= "" and 64 or 40), ZIndex = 8, Parent = body,
                })
                AddCorner(row, 9)
                Uranium:_BindTheme(row, "BackgroundColor3", "InputBg")
                local heading
                if title ~= "" then
                    heading = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 5),
                        Size = UDim2.new(1, -20, 0, 17), FontFace = Uranium.Fonts.Medium,
                        Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = row,
                    })
                    Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                end
                local holder = Create("Frame", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(5, title ~= "" and 27 or 5),
                    Size = UDim2.new(1, -10, 0, 30), ZIndex = 9, Parent = row,
                }, {
                    Create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
                })
                local obj = { Type = "SegmentedControl", Value = value, Options = options }
                local buttons = {}
                local function valueOf(option) return type(option) == "table" and (option.Value ~= nil and option.Value or option.Name) or option end
                local function labelOf(option) return type(option) == "table" and (option.Title or option.Label or option.Name or tostring(option.Value)) or tostring(option) end
                local function render()
                    for _, entry in ipairs(buttons) do
                        local active = entry.Value == value
                        entry.Button.BackgroundColor3 = active and Uranium.Theme.AccentDark or Uranium.Theme.ElementBg
                        entry.Button.TextColor3 = active and Uranium.Theme.Accent or Uranium.Theme.TextSecondary
                    end
                end
                local function build()
                    for _, entry in ipairs(buttons) do if entry.Button.Parent then entry.Button:Destroy() end end
                    table.clear(buttons)
                    for index, option in ipairs(options) do
                        local v = valueOf(option)
                        local button = Create("TextButton", {
                            BackgroundColor3 = Uranium.Theme.ElementBg,
                            Size = UDim2.new(1 / math.max(#options, 1), -3, 1, 0),
                            Text = labelOf(option), FontFace = Uranium.Fonts.Medium,
                            TextColor3 = Uranium.Theme.TextSecondary, TextSize = 10,
                            TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = index, ZIndex = 10, Parent = holder,
                        })
                        AddCorner(button, 6)
                        table.insert(buttons, { Button = button, Value = v })
                        button.MouseButton1Click:Connect(function() obj:SetValue(v) end)
                    end
                    render()
                end
                function obj:SetValue(nextValue, silent)
                    local found = false
                    for _, option in ipairs(options) do if valueOf(option) == nextValue then found = true break end end
                    if not found then return false end
                    local previous = value
                    value, obj.Value = nextValue, nextValue
                    render()
                    if not silent and callback then Uranium:SafeCallback("SegmentedControl:" .. title, callback, value) end
                    return previous ~= value
                end
                function obj:GetValue() return value end
                function obj:SetOptions(nextOptions)
                    options = type(nextOptions) == "table" and nextOptions or {}
                    obj.Options = options
                    build()
                end
                build()
                Uranium:_BindThemeCallback(row, function() render() end)
                RegisterItem(row, title .. " " .. table.concat((function()
                    local result = {}
                    for _, option in ipairs(options) do table.insert(result, labelOf(option)) end
                    return result
                end)(), " "), obj, { Flag = cfg.Flag, Title = title, _TitleLabel = heading, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return obj
            end

            -- ================================================================
            -- CONTROL: SEARCH BOX
            -- ================================================================
            function Section:AddSearchBox(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Search"
                local value = tostring(cfg.Default or "")
                local placeholder = cfg.Placeholder or "Search..."
                local callback = cfg.Callback
                local validation = cfg.Validation or {}
                local row = Create("Frame", {
                    Name = "SearchBox_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 40), ZIndex = 8, Parent = body,
                })
                AddCorner(row, 9)
                local stroke = AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(row, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local heading = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
                    Size = UDim2.new(0.35, -10, 1, 0), FontFace = Uranium.Fonts.Medium,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = row,
                })
                Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                local input = Create("TextBox", {
                    BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.new(0.35, 0, 0.5, -13),
                    Size = UDim2.new(0.65, -10, 0, 26), PlaceholderText = placeholder,
                    Text = value, FontFace = Uranium.Fonts.Regular, TextSize = 11,
                    TextColor3 = Uranium.Theme.TextPrimary, PlaceholderColor3 = Uranium.Theme.TextMuted,
                    TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 9, Parent = row,
                })
                AddCorner(input, 6)
                Uranium:_BindTheme(input, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(input, "TextColor3", "TextPrimary")
                local obj = { Type = "SearchBox", Value = value, _Input = input, _ValidationMessage = nil }
                local updating = false
                local function validate()
                    local ok, message = Uranium.Validation.Validate(value, validation)
                    obj._ValidationMessage = ok and nil or message
                    stroke.Color = ok and Uranium.Theme.ElementStroke or Uranium.Theme.Negative
                    if not ok and cfg.OnValidationFailed then Uranium:SafeCallback("SearchBox.Validation", cfg.OnValidationFailed, value, message) end
                    return ok, message
                end
                function obj:SetValue(nextValue, silent)
                    if self._Destroyed then return false end
                    local nextText = tostring(nextValue or "")
                    local previous = value
                    value, obj.Value = nextText, nextText
                    updating = true
                    input.Text = nextText
                    updating = false
                    local valid = validate()
                    if not silent and valid and callback then Uranium:SafeCallback("SearchBox:" .. title, callback, value) end
                    return previous ~= value
                end
                function obj:GetValue() return value end
                function obj:Validate() return validate() end
                function obj:Clear() return self:SetValue("") end
                input:GetPropertyChangedSignal("Text"):Connect(function()
                    if updating then return end
                    local previous = value
                    value, obj.Value = input.Text, input.Text
                    local valid = validate()
                    if previous ~= value then obj:NotifyChanged(value, previous) end
                    if valid and callback then Uranium:SafeCallback("SearchBox:" .. title, callback, value) end
                end)
                RegisterItem(row, title .. " " .. placeholder, obj, {
                    Flag = cfg.Flag, Title = title, _TitleLabel = heading, Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return obj
            end

            -- ================================================================
            -- CONTROL: DATA TABLE (SCRIPT DATA, NOT CHARTS)
            -- ================================================================
            function Section:AddDataTable(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Data"
                local columns = cfg.Columns or {}
                local data = table.clone(cfg.Data or {})
                local selected = nil
                local filter = ""
                local sortKey = cfg.SortBy
                local ascending = cfg.Ascending ~= false
                local rowHeight = math.clamp(tonumber(cfg.RowHeight) or 30, 24, 48)
                local maxHeight = math.clamp(tonumber(cfg.Height) or 190, 90, 420)
                local rowCallback = cfg.Callback
                local wrap = Create("Frame", {
                    Name = "DataTable_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local heading = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(11, 7),
                    Size = UDim2.new(1, -22, 0, 18), FontFace = Uranium.Fonts.Bold,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                })
                Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                local search
                local topOffset = 31
                if cfg.Searchable ~= false then
                    search = Create("TextBox", {
                        BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.fromOffset(9, 29),
                        Size = UDim2.new(1, -18, 0, 26), PlaceholderText = cfg.SearchPlaceholder or "Filter rows...",
                        Text = "", ClearTextOnFocus = false, FontFace = Uranium.Fonts.Regular,
                        TextColor3 = Uranium.Theme.TextPrimary, PlaceholderColor3 = Uranium.Theme.TextMuted,
                        TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                    })
                    AddCorner(search, 6)
                    Uranium:_BindTheme(search, "BackgroundColor3", "InputBg")
                    Uranium:_BindTheme(search, "TextColor3", "TextPrimary")
                    topOffset = 61
                end
                local header = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg, BackgroundTransparency = 0.1,
                    Position = UDim2.fromOffset(9, topOffset), Size = UDim2.new(1, -18, 0, 25),
                    ZIndex = 9, Parent = wrap,
                })
                AddCorner(header, 5)
                local scroll = Create("ScrollingFrame", {
                    BackgroundTransparency = 1, BorderSizePixel = 0,
                    Position = UDim2.fromOffset(9, topOffset + 28),
                    Size = UDim2.new(1, -18, 0, maxHeight),
                    CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    ScrollBarThickness = 3, ScrollBarImageColor3 = Uranium.Theme.Accent,
                    ZIndex = 9, Parent = wrap,
                }, {
                    Create("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
                })
                local emptyLabel = Create("TextLabel", {
                    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 0,
                    Text = cfg.EmptyText or "No entries found", FontFace = Uranium.Fonts.Regular,
                    TextColor3 = Uranium.Theme.TextMuted, TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Center, Visible = false,
                    ZIndex = 10, Parent = scroll,
                })
                Uranium:_BindTheme(emptyLabel, "TextColor3", "TextMuted")
                local obj = { Type = "DataTable", Value = nil, Data = data, Columns = columns, _Rows = {} }
                local function columnWidth(column, index)
                    if tonumber(column.Width) then return math.clamp(tonumber(column.Width), 0.08, 0.9) end
                    return 1 / math.max(#columns, 1)
                end
                local function readCell(row, column)
                    local value = row[column.Key]
                    if type(column.Format) == "function" then
                        local ok, formatted = pcall(column.Format, value, row)
                        if ok then value = formatted end
                    end
                    if value == nil then value = "" end
                    return tostring(value)
                end
                local headerX = 0
                for index, column in ipairs(columns) do
                    local width = columnWidth(column, index)
                    local label = Create("TextLabel", {
                        BackgroundTransparency = 1, Position = UDim2.new(headerX, 0, 0, 0),
                        Size = UDim2.new(width, -4, 1, 0), Text = tostring(column.Title or column.Key or ("Column " .. index)),
                        FontFace = Uranium.Fonts.Bold, TextColor3 = Uranium.Theme.TextSecondary,
                        TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = index, ZIndex = 10, Parent = header,
                    })
                    headerX += width
                    Uranium:_BindTheme(label, "TextColor3", "TextSecondary")
                    if cfg.Sortable ~= false and column.Key then
                        label.InputBegan:Connect(function(input)
                            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                                if sortKey == column.Key then ascending = not ascending else sortKey = column.Key; ascending = true end
                                obj:SetSort(sortKey, ascending)
                            end
                        end)
                        label.Active = true
                    end
                end
                local function rowMatches(row)
                    if filter == "" then return true end
                    local query = string.lower(filter)
                    for _, column in ipairs(columns) do
                        if string.find(string.lower(readCell(row, column)), query, 1, true) then return true end
                    end
                    return false
                end
                local function getVisibleRows()
                    local result = {}
                    for index, row in ipairs(data) do
                        if rowMatches(row) then table.insert(result, { Row = row, Index = index }) end
                    end
                    if sortKey then
                        table.sort(result, function(left, right)
                            local a, b = left.Row[sortKey], right.Row[sortKey]
                            if type(a) == "number" and type(b) == "number" then
                                return ascending and a < b or (not ascending and a > b)
                            end
                            a, b = string.lower(tostring(a or "")), string.lower(tostring(b or ""))
                            return ascending and a < b or (not ascending and a > b)
                        end)
                    end
                    return result
                end
                local function refresh()
                    for _, row in ipairs(obj._Rows) do if row and row.Parent then row:Destroy() end end
                    table.clear(obj._Rows)
                    local visibleRows = getVisibleRows()
                    emptyLabel.Visible = #visibleRows == 0
                    for order, entry in ipairs(visibleRows) do
                        local rowButton = Create("TextButton", {
                            BackgroundColor3 = entry.Row == selected and Uranium.Theme.AccentDark or Uranium.Theme.InputBg,
                            BackgroundTransparency = entry.Row == selected and 0.04 or 0.45,
                            Size = UDim2.new(1, 0, 0, rowHeight), Text = "",
                            AutoButtonColor = false, LayoutOrder = order, ZIndex = 10, Parent = scroll,
                        })
                        AddCorner(rowButton, 5)
                        local x = 0
                        for index, column in ipairs(columns) do
                            local width = columnWidth(column, index)
                            local cell = Create("TextLabel", {
                                BackgroundTransparency = 1, Position = UDim2.new(x, 0, 0, 0),
                                Size = UDim2.new(width, -5, 1, 0), Text = readCell(entry.Row, column),
                                FontFace = Uranium.Fonts.Regular,
                                TextColor3 = entry.Row == selected and Uranium.Theme.Accent or Uranium.Theme.TextPrimary,
                                TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
                                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 11, Parent = rowButton,
                            })
                            Uranium:_BindTheme(cell, "TextColor3", entry.Row == selected and "Accent" or "TextPrimary")
                            x += width
                        end
                        rowButton.MouseEnter:Connect(function()
                            if entry.Row ~= selected then rowButton.BackgroundTransparency = 0.2 end
                        end)
                        rowButton.MouseLeave:Connect(function()
                            if entry.Row ~= selected then rowButton.BackgroundTransparency = 0.45 end
                        end)
                        rowButton.MouseButton1Click:Connect(function()
                            local previous = selected
                            selected, obj.Value = entry.Row, entry.Row
                            refresh()
                            if previous ~= selected then obj:NotifyChanged(selected, previous) end
                            if rowCallback then Uranium:SafeCallback("DataTable:" .. title, rowCallback, entry.Row, entry.Index) end
                        end)
                        rowButton.InputBegan:Connect(function(input)
                            if input.UserInputType == Enum.UserInputType.MouseButton2 and cfg.RowContextMenu then
                                local menu = type(cfg.RowContextMenu) == "function" and cfg.RowContextMenu(entry.Row, entry.Index) or cfg.RowContextMenu
                                if type(menu) == "table" then Window:ShowContextMenu(menu, UserInputService:GetMouseLocation()) end
                            end
                        end)
                        table.insert(obj._Rows, rowButton)
                    end
                end
                function obj:SetData(nextData)
                    data = type(nextData) == "table" and table.clone(nextData) or {}
                    obj.Data = data
                    if selected then
                        local stillExists = false
                        for _, row in ipairs(data) do if row == selected then stillExists = true break end end
                        if not stillExists then selected, obj.Value = nil, nil end
                    end
                    refresh()
                end
                function obj:GetData() return table.clone(data) end
                function obj:SetFilter(query)
                    filter = tostring(query or "")
                    if search then search.Text = filter end
                    refresh()
                end
                function obj:SetSort(key, isAscending)
                    sortKey = key
                    if isAscending ~= nil then ascending = isAscending == true end
                    refresh()
                end
                function obj:GetSort() return sortKey, ascending end
                function obj:SetValue(nextValue, silent)
                    local nextRow = type(nextValue) == "number" and data[nextValue] or nextValue
                    local found = false
                    for _, row in ipairs(data) do if row == nextRow then found = true break end end
                    if not found then return false end
                    local previous = selected
                    selected, obj.Value = nextRow, nextRow
                    refresh()
                    if not silent and rowCallback then Uranium:SafeCallback("DataTable:" .. title, rowCallback, nextRow) end
                    return previous ~= selected
                end
                function obj:GetValue() return selected end
                function obj:GetSelected() return selected end
                function obj:ClearSelection()
                    local previous = selected
                    selected, obj.Value = nil, nil
                    refresh()
                    if previous then obj:NotifyChanged(nil, previous) end
                end
                if search then
                    search:GetPropertyChangedSignal("Text"):Connect(function()
                        filter = search.Text
                        refresh()
                    end)
                end
                refresh()
                RegisterItem(wrap, title, obj, { Title = title, _TitleLabel = heading, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return obj
            end

            -- ================================================================
            -- CONTROL: TREE VIEW (HIERARCHICAL SCRIPT OPTIONS)
            -- ================================================================
            function Section:AddTreeView(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Options"
                local nodes = table.clone(cfg.Nodes or {})
                local expanded = {}
                local selected = nil
                local filter = ""
                local rowHeight = math.clamp(tonumber(cfg.RowHeight) or 27, 22, 38)
                local wrap = Create("Frame", {
                    Name = "TreeView_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local heading = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 7),
                    Size = UDim2.new(1, -20, 0, 18), FontFace = Uranium.Fonts.Bold,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                })
                Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                local search = Create("TextBox", {
                    BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.fromOffset(9, 29),
                    Size = UDim2.new(1, -18, 0, 25), PlaceholderText = cfg.SearchPlaceholder or "Filter tree...",
                    Text = "", ClearTextOnFocus = false, FontFace = Uranium.Fonts.Regular,
                    TextColor3 = Uranium.Theme.TextPrimary, PlaceholderColor3 = Uranium.Theme.TextMuted,
                    TextSize = 10, ZIndex = 9, Parent = wrap,
                })
                AddCorner(search, 6)
                Uranium:_BindTheme(search, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(search, "TextColor3", "TextPrimary")
                local scroll = Create("ScrollingFrame", {
                    BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(9, 59),
                    Size = UDim2.new(1, -18, 0, math.clamp(tonumber(cfg.Height) or 180, 90, 360)),
                    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    ScrollBarThickness = 3, ScrollBarImageColor3 = Uranium.Theme.Accent,
                    ZIndex = 9, Parent = wrap,
                }, { Create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
                local obj = { Type = "TreeView", Value = nil, Nodes = nodes, _Rows = {} }
                local function nodeLabel(node)
                    return tostring(node.Title or node.Name or node.Label or node.Value or "")
                end
                local function nodeValue(node)
                    local candidates = { "Value", "Id", "Name", "Title", "Label" }
                    for _, key in ipairs(candidates) do
                        local candidate = node[key]
                        local candidateType = type(candidate)
                        if candidateType == "string" or candidateType == "number" or candidateType == "boolean" then
                            return candidate
                        end
                    end
                    return nodeLabel(node)
                end
                local function nodeKey(node, path, index)
                    return tostring(node.Id or path .. "/" .. nodeLabel(node) .. ":" .. tostring(index))
                end
                local function nodeMatches(node, query)
                    if query == "" or string.find(string.lower(nodeLabel(node)), query, 1, true) then return true end
                    for _, child in ipairs(node.Children or {}) do
                        if nodeMatches(child, query) then return true end
                    end
                    return false
                end
                local function clearRows()
                    for _, row in ipairs(obj._Rows) do if row and row.Parent then row:Destroy() end end
                    table.clear(obj._Rows)
                end
                local function render()
                    clearRows()
                    local query = string.lower(filter)
                    local order = 0
                    local function addNodes(list, depth, parentPath)
                        for index, node in ipairs(list or {}) do
                            local path = nodeKey(node, parentPath, index)
                            local children = node.Children or {}
                            local hasChildren = #children > 0
                            local matches = nodeMatches(node, query)
                            if matches then
                                order += 1
                                local isExpanded = expanded[path] == true or (query ~= "")
                                local row = Create("TextButton", {
                                    BackgroundColor3 = selected == nodeValue(node) and Uranium.Theme.AccentDark or Uranium.Theme.InputBg,
                                    BackgroundTransparency = selected == nodeValue(node) and 0.08 or 0.55,
                                    Size = UDim2.new(1, 0, 0, rowHeight), Text = "",
                                    AutoButtonColor = false, LayoutOrder = order, ZIndex = 10, Parent = scroll,
                                })
                                AddCorner(row, 5)
                                local disclosure = Create("TextLabel", {
                                    BackgroundTransparency = 1, Position = UDim2.fromOffset(6 + depth * 14, 0),
                                    Size = UDim2.fromOffset(18, rowHeight),
                                    Text = hasChildren and (isExpanded and "▾" or "▸") or "·",
                                    FontFace = Uranium.Fonts.Bold, TextColor3 = Uranium.Theme.Accent,
                                    TextSize = 12, ZIndex = 11, Parent = row,
                                })
                                Uranium:_BindTheme(disclosure, "TextColor3", "Accent")
                                local label = Create("TextLabel", {
                                    BackgroundTransparency = 1, Position = UDim2.fromOffset(25 + depth * 14, 0),
                                    Size = UDim2.new(1, -(34 + depth * 14), 1, 0),
                                    Text = nodeLabel(node), FontFace = Uranium.Fonts.Medium,
                                    TextColor3 = Uranium.Theme.TextPrimary, TextSize = 10,
                                    TextXAlignment = Enum.TextXAlignment.Left,
                                    TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 11, Parent = row,
                                })
                                Uranium:_BindTheme(label, "TextColor3", "TextPrimary")
                                row.MouseEnter:Connect(function()
                                    if selected ~= nodeValue(node) then row.BackgroundTransparency = 0.2 end
                                end)
                                row.MouseLeave:Connect(function()
                                    if selected ~= nodeValue(node) then row.BackgroundTransparency = 0.55 end
                                end)
                                row.MouseButton1Click:Connect(function()
                                    if hasChildren then
                                        expanded[path] = not isExpanded
                                        render()
                                    else
                                        local previous = selected
                                        selected = nodeValue(node)
                                        obj.Value = selected
                                        render()
                                        if previous ~= selected then obj:NotifyChanged(selected, previous) end
                                        if cfg.Callback then Uranium:SafeCallback("TreeView:" .. title, cfg.Callback, node) end
                                    end
                                end)
                                row.InputBegan:Connect(function(input)
                                    if input.UserInputType == Enum.UserInputType.MouseButton2 and node.ContextMenu then
                                        local menu = type(node.ContextMenu) == "function" and node.ContextMenu(node) or node.ContextMenu
                                        if type(menu) == "table" then Window:ShowContextMenu(menu, UserInputService:GetMouseLocation()) end
                                    end
                                end)
                                table.insert(obj._Rows, row)
                                if hasChildren and isExpanded then addNodes(children, depth + 1, path) end
                            end
                        end
                    end
                    addNodes(nodes, 0, "root")
                end
                function obj:SetNodes(nextNodes)
                    nodes = type(nextNodes) == "table" and table.clone(nextNodes) or {}
                    obj.Nodes = nodes
                    selected, obj.Value = nil, nil
                    render()
                end
                function obj:GetNodes() return table.clone(nodes) end
                function obj:SetFilter(query)
                    filter = tostring(query or "")
                    search.Text = filter
                    render()
                end
                function obj:SetValue(nextValue, silent)
                    local selectedNode
                    local function findNode(list)
                        for _, node in ipairs(list or {}) do
                            if nodeValue(node) == nextValue then return node end
                            local childMatch = findNode(node.Children)
                            if childMatch then return childMatch end
                        end
                        return nil
                    end
                    selectedNode = findNode(nodes)
                    if not selectedNode then return false end
                    local previous = selected
                    selected, obj.Value = nextValue, nextValue
                    render()
                    if not silent and cfg.Callback then Uranium:SafeCallback("TreeView:" .. title, cfg.Callback, selectedNode) end
                    return previous ~= selected
                end
                function obj:GetValue() return selected end
                function obj:ExpandAll()
                    local function walk(list, path)
                        for index, node in ipairs(list or {}) do
                            local key = nodeKey(node, path, index)
                            if #(node.Children or {}) > 0 then expanded[key] = true; walk(node.Children, key) end
                        end
                    end
                    walk(nodes, "root"); render()
                end
                function obj:CollapseAll() table.clear(expanded); render() end
                search:GetPropertyChangedSignal("Text"):Connect(function() filter = search.Text; render() end)
                render()
                RegisterItem(wrap, title, obj, {
                    Flag = cfg.Flag, Title = title, _TitleLabel = heading,
                    Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return obj
            end

            -- ================================================================
            -- CONTROL: SCRIPT LOG / TEXT OUTPUT
            -- ================================================================
            function Section:AddLog(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Log"
                local maxEntries = math.clamp(tonumber(cfg.MaxEntries) or 80, 10, 500)
                local entries = {}
                local wrap = Create("Frame", {
                    Name = "ScriptLog_" .. title, BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 8, Parent = body,
                })
                AddCorner(wrap, 9)
                local stroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local heading = Create("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 7),
                    Size = UDim2.new(1, -80, 0, 18), FontFace = Uranium.Fonts.Bold,
                    Text = title, TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = wrap,
                })
                Uranium:_BindTheme(heading, "TextColor3", "TextPrimary")
                local clearButton = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.InputBg, Position = UDim2.new(1, -57, 0, 5),
                    Size = UDim2.fromOffset(48, 22), Text = "Clear",
                    FontFace = Uranium.Fonts.Medium, TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 9, ZIndex = 10, Parent = wrap,
                })
                AddCorner(clearButton, 6)
                Uranium:_BindTheme(clearButton, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(clearButton, "TextColor3", "TextSecondary")
                local scroll = Create("ScrollingFrame", {
                    BackgroundColor3 = Uranium.Theme.InputBg, BackgroundTransparency = 0.15,
                    Position = UDim2.fromOffset(8, 32), Size = UDim2.new(1, -16, 0, math.clamp(tonumber(cfg.Height) or 130, 70, 300)),
                    BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    ScrollBarThickness = 3, ScrollBarImageColor3 = Uranium.Theme.Accent,
                    ZIndex = 9, Parent = wrap,
                }, {
                    Create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
                    Create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
                })
                AddCorner(scroll, 6)
                Uranium:_BindTheme(scroll, "BackgroundColor3", "InputBg")
                local obj = { Type = "Log", Entries = entries, _Rows = {}, AutoScroll = cfg.AutoScroll ~= false }
                local colors = {
                    Info = Uranium.Theme.TextSecondary,
                    Success = Uranium.Theme.Positive,
                    Warning = Uranium.Theme.Warning,
                    Error = Uranium.Theme.Negative,
                }
                local colorKeys = {
                    Info = "TextSecondary",
                    Success = "Positive",
                    Warning = "Warning",
                    Error = "Negative",
                }
                function obj:Append(message, level)
                    level = tostring(level or "Info")
                    if not colors[level] then level = "Info" end
                    local entry = { Message = tostring(message), Level = level, Time = os.time() }
                    table.insert(entries, entry)
                    while #entries > maxEntries do table.remove(entries, 1) end
                    for _, row in ipairs(obj._Rows) do if row and row.Parent then row:Destroy() end end
                    table.clear(obj._Rows)
                    for index, item in ipairs(entries) do
                        local row = Create("TextLabel", {
                            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                            AutomaticSize = Enum.AutomaticSize.Y,
                            Text = os.date("%H:%M:%S", item.Time) .. "  [" .. item.Level:upper() .. "]  " .. item.Message,
                            FontFace = Uranium.Fonts.Regular, TextColor3 = colors[item.Level],
                            TextSize = 10, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                            LayoutOrder = index, ZIndex = 10, Parent = scroll,
                        })
                        Uranium:_BindTheme(row, "TextColor3", colorKeys[item.Level])
                        table.insert(obj._Rows, row)
                    end
                    if obj.AutoScroll then
                        task.defer(function()
                            if scroll and scroll.Parent then
                                scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteSize.Y))
                            end
                        end)
                    end
                    if cfg.OnEntry then Uranium:SafeCallback("Log.OnEntry", cfg.OnEntry, entry) end
                    return entry
                end
                function obj:Clear()
                    table.clear(entries)
                    for _, row in ipairs(obj._Rows) do if row and row.Parent then row:Destroy() end end
                    table.clear(obj._Rows)
                end
                function obj:GetEntries()
                    local copy = {}
                    for index, entry in ipairs(entries) do copy[index] = table.clone(entry) end
                    return copy
                end
                function obj:SetMaxEntries(value)
                    maxEntries = math.clamp(tonumber(value) or maxEntries, 10, 500)
                    while #entries > maxEntries do table.remove(entries, 1) end
                    local copy = {}
                    for index, entry in ipairs(entries) do copy[index] = table.clone(entry) end
                    self:Clear()
                    for _, entry in ipairs(copy) do self:Append(entry.Message, entry.Level) end
                end
                clearButton.MouseButton1Click:Connect(function() obj:Clear() end)
                if cfg.DefaultText then obj:Append(cfg.DefaultText, "Info") end
                RegisterItem(wrap, title, obj, {
                    Title = title, _TitleLabel = heading, Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return obj
            end

            -- ================================================================
            -- CONTROL: KEYBIND
            -- ================================================================
            function Section:AddKeybind(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Keybind"
                local key
                if cfg.Default == false then
                    key = nil
                else
                    key = cfg.Default or Enum.KeyCode.F
                end
                local mode = cfg.Mode or "Toggle"
                local validModes = { Toggle = true, Hold = true, Always = true, Press = true }
                if not validModes[mode] then mode = "Toggle" end
                local callback = cfg.Callback
                local changedCallback = cfg.ChangedCallback
                local activeState = (mode == "Always")
                local listening = false

                local row = Create("Frame", {
                    Name = "Keybind_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 38),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(row, 9)
                local rowStroke = AddStroke(row, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(row, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(rowStroke, "Color", "ElementStroke")

                local kTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -90, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = row,
                })
                Uranium:_BindTheme(kTitle, "TextColor3", "TextPrimary")

                local keyBtn = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(1, -76, 0.5, -12),
                    Size = UDim2.fromOffset(66, 24),
                    FontFace = Uranium.Fonts.Bold,
                    Text = FormatKeyName(key),
                    TextColor3 = Uranium.Theme.Accent,
                    TextSize = 11,
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = row,
                })
                AddCorner(keyBtn, 7)
                local kbStroke = AddStroke(keyBtn, Uranium.Theme.ElementStroke, 1)
                Uranium:_BindTheme(keyBtn, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(keyBtn, "TextColor3", "Accent")
                Uranium:_BindTheme(kbStroke, "Color", "ElementStroke")

                local KeyObj = { Type = "Keybind", Value = key, Mode = mode }

                function KeyObj:GetState()
                    return mode == "Always" or ((mode == "Toggle" or mode == "Hold") and activeState)
                end

                local entry = {
                    Key = key,
                    OnPress = function()
                        if listening then return end
                        if mode == "Press" then
                            if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, true) end) end
                        elseif mode == "Toggle" then
                            activeState = not activeState
                            if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, activeState) end) end
                        elseif mode == "Hold" then
                            activeState = true
                            if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, true) end) end
                        end
                    end,
                    OnRelease = function()
                        if mode == "Hold" and activeState then
                            activeState = false
                            if callback then task.spawn(function() Uranium:SafeCallback("Control", callback, false) end) end
                        end
                    end,
                }
                table.insert(Window._Keybinds, entry)

                function KeyObj:SetKey(newKey)
                    if newKey ~= nil and typeof(newKey) ~= "EnumItem" then return false end
                    key = newKey
                    KeyObj.Value = key
                    entry.Key = key
                    keyBtn.Text = FormatKeyName(key)
                    return true
                end

                function KeyObj:GetKey()
                    return key
                end

                function KeyObj:SetMode(nextMode)
                    if not validModes[nextMode] then return false end
                    mode = nextMode
                    KeyObj.Mode = nextMode
                    activeState = nextMode == "Always"
                    return true
                end

                function KeyObj:GetMode()
                    return mode
                end

                keyBtn.MouseButton1Click:Connect(function()
                    if listening then return end
                    listening = true
                    keyBtn.Text = "Press..."
                    local conn
                    conn = UserInputService.InputBegan:Connect(function(inp)
                        local chosen
                        local accepted = false
                        if inp.UserInputType == Enum.UserInputType.Keyboard then
                            if inp.KeyCode == Enum.KeyCode.Escape then
                                chosen = nil
                                accepted = true
                            else
                                chosen = inp.KeyCode
                                accepted = true
                            end
                        elseif inp.UserInputType == Enum.UserInputType.MouseButton2 or inp.UserInputType == Enum.UserInputType.MouseButton3 then
                            chosen = inp.UserInputType
                            accepted = true
                        end
                        if accepted then
                            KeyObj:SetKey(chosen)
                            listening = false
                            conn:Disconnect()
                            if changedCallback then
                                task.spawn(function()
                                    Uranium:SafeCallback("Keybind.Changed:" .. title, changedCallback, key)
                                end)
                            end
                        end
                    end)
                end)

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = KeyObj
                end
                RegisterItem(row, title, KeyObj, { Flag = cfg.Flag, Title = title, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return KeyObj
            end

            function Section:AddKeyPicker(cfg)
                return self:AddKeybind(cfg)
            end

            -- ================================================================
            -- CONTROL: COLOR PICKER (MOUSE + TOUCH)
            -- ================================================================
            function Section:AddColorPicker(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Color"
                local color = cfg.Default or Uranium.Theme.Accent
                local callback = cfg.Callback
                local allowTransparency = cfg.AllowTransparency == true or cfg.Transparency ~= nil
                local transparency = math.clamp(tonumber(cfg.Transparency) or 0, 0, 1)
                local h, s, v = Color3.toHSV(color)
                local opened = false

                local wrap = Create("Frame", {
                    Name = "ColorPicker_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ClipsDescendants = true,
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(wrap, 9)
                local wrapStroke = AddStroke(wrap, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(wrap, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(wrapStroke, "Color", "ElementStroke")

                local topRow = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 9,
                    Parent = wrap,
                })

                local cTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -60, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 10,
                    Parent = topRow,
                })
                Uranium:_BindTheme(cTitle, "TextColor3", "TextPrimary")

                local swatch = Create("Frame", {
                    BackgroundColor3 = color,
                    BackgroundTransparency = transparency,
                    Position = UDim2.new(1, -44, 0.5, -10),
                    Size = UDim2.fromOffset(32, 20),
                    ZIndex = 10,
                    Parent = topRow,
                })
                AddCorner(swatch, 6)
                AddStroke(swatch, Color3.fromRGB(255, 255, 255), 1, 0.78)

                local pickerBody = Create("Frame", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, 38),
                    Size = UDim2.new(1, 0, 0, allowTransparency and 174 or 152),
                    Visible = false,
                    ZIndex = 9,
                    Parent = wrap,
                }, {
                    Create("UIPadding", {
                        PaddingLeft = UDim.new(0, 10),
                        PaddingRight = UDim.new(0, 10),
                        PaddingBottom = UDim.new(0, 10),
                    }),
                })

                local svBox = Create("TextButton", {
                    BackgroundColor3 = Color3.fromHSV(h, 1, 1),
                    Size = UDim2.new(1, 0, 0, 92),
                    Text = "",
                    AutoButtonColor = false,
                    ClipsDescendants = true,
                    ZIndex = 10,
                    Parent = pickerBody,
                })
                AddCorner(svBox, 7)

                Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 11,
                    Parent = svBox,
                }, {
                    Create("UICorner", { CornerRadius = UDim.new(0, 7) }),
                    Create("UIGradient", { Transparency = NumberSequence.new(0, 1) }),
                })

                Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 12,
                    Parent = svBox,
                }, {
                    Create("UICorner", { CornerRadius = UDim.new(0, 7) }),
                    Create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }),
                })

                local svCursor = Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Position = UDim2.new(s, -5, 1 - v, -5),
                    Size = UDim2.fromOffset(10, 10),
                    ZIndex = 13,
                    Parent = svBox,
                })
                AddCorner(svCursor, 5)
                AddStroke(svCursor, Color3.fromRGB(0, 0, 0), 1.5)

                local hueBar = Create("TextButton", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Position = UDim2.fromOffset(0, 100),
                    Size = UDim2.new(1, 0, 0, 12),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 10,
                    Parent = pickerBody,
                }, {
                    Create("UIGradient", {
                        Color = ColorSequence.new({
                            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
                            ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                            ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                            ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
                            ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                            ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
                        }),
                    }),
                })
                AddCorner(hueBar, 6)

                local hueCursor = Create("Frame", {
                    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                    Position = UDim2.new(h, -4, 0.5, -7),
                    Size = UDim2.fromOffset(8, 14),
                    ZIndex = 11,
                    Parent = hueBar,
                })
                AddCorner(hueCursor, 4)
                AddStroke(hueCursor, Color3.fromRGB(0, 0, 0), 1)

                local hexBox = Create("TextBox", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.fromOffset(0, 118),
                    Size = UDim2.new(1, 0, 0, 24),
                    FontFace = Uranium.Fonts.Medium,
                    Text = ColorToHex(color),
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 11,
                    ClearTextOnFocus = false,
                    ZIndex = 10,
                    Parent = pickerBody,
                })
                AddCorner(hexBox, 6)
                AddStroke(hexBox, Uranium.Theme.ElementStroke, 1)

                local ColorObj = {
                    Type = "ColorPicker",
                    Value = color,
                    Transparency = transparency,
                    _Connections = CreateConnectionManager(),
                }

                local alphaTrack, alphaFill, alphaThumb
                if allowTransparency then
                    alphaTrack = Create("TextButton", {
                        Name = "TransparencyTrack",
                        BackgroundColor3 = Uranium.Theme.InputBg,
                        Position = UDim2.fromOffset(0, 154),
                        Size = UDim2.new(1, 0, 0, 8),
                        Text = "",
                        AutoButtonColor = false,
                        ZIndex = 10,
                        Parent = pickerBody,
                    })
                    AddCorner(alphaTrack, 4)
                    Uranium:_BindTheme(alphaTrack, "BackgroundColor3", "InputBg")
                    alphaFill = Create("Frame", {
                        BackgroundColor3 = color,
                        Size = UDim2.new(1 - transparency, 0, 1, 0),
                        ZIndex = 11,
                        Parent = alphaTrack,
                    })
                    AddCorner(alphaFill, 4)
                    alphaThumb = Create("Frame", {
                        BackgroundColor3 = Uranium.Theme.TextPrimary,
                        Position = UDim2.new(1 - transparency, -5, 0.5, -6),
                        Size = UDim2.fromOffset(10, 12),
                        ZIndex = 12,
                        Parent = alphaTrack,
                    })
                    AddCorner(alphaThumb, 4)
                    Uranium:_BindTheme(alphaThumb, "BackgroundColor3", "TextPrimary")
                end

                local function ApplyHSV(silent)
                    color = Color3.fromHSV(h, s, v)
                    ColorObj.Value = color
                    ColorObj.Transparency = transparency
                    swatch.BackgroundColor3 = color
                    swatch.BackgroundTransparency = transparency
                    if alphaFill then alphaFill.BackgroundColor3 = color end
                    if alphaFill then alphaFill.Size = UDim2.new(1 - transparency, 0, 1, 0) end
                    if alphaThumb then alphaThumb.Position = UDim2.new(1 - transparency, -5, 0.5, -6) end
                    svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                    svCursor.Position = UDim2.new(s, -5, 1 - v, -5)
                    hueCursor.Position = UDim2.new(h, -4, 0.5, -7)
                    hexBox.Text = ColorToHex(color)
                    if not silent and callback then
                        task.spawn(function() Uranium:SafeCallback("Control", callback, color, transparency) end)
                    end
                end

                function ColorObj:SetValue(newColor, silent)
                    if typeof(newColor) ~= "Color3" then return false end
                    h, s, v = Color3.toHSV(newColor)
                    ApplyHSV(silent)
                    return true
                end

                function ColorObj:GetValue()
                    return color
                end

                function ColorObj:SetTransparency(nextTransparency, silent)
                    local nextValue = tonumber(nextTransparency)
                    if not nextValue then return false end
                    transparency = math.clamp(nextValue, 0, 1)
                    ApplyHSV(silent)
                    return true
                end

                function ColorObj:GetTransparency()
                    return transparency
                end

                function ColorObj:SetValueRGB(newColor, nextTransparency, silent)
                    if typeof(newColor) ~= "Color3" then return false end
                    h, s, v = Color3.toHSV(newColor)
                    if nextTransparency ~= nil then
                        local nextValue = tonumber(nextTransparency)
                        if nextValue then transparency = math.clamp(nextValue, 0, 1) end
                    end
                    ApplyHSV(silent)
                    return true
                end

                local dragSV, dragHue, dragAlpha = false, false, false

                svBox.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        dragSV = true
                        s = math.clamp((inp.Position.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
                        v = 1 - math.clamp((inp.Position.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
                        ApplyHSV()
                    end
                end)

                hueBar.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        dragHue = true
                        h = math.clamp((inp.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
                        ApplyHSV()
                    end
                end)
                if alphaTrack then
                    alphaTrack.InputBegan:Connect(function(inp)
                        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                            dragAlpha = true
                            local amount = math.clamp((inp.Position.X - alphaTrack.AbsolutePosition.X) / math.max(alphaTrack.AbsoluteSize.X, 1), 0, 1)
                            transparency = 1 - amount
                            ApplyHSV()
                        end
                    end)
                end

                ColorObj._Connections:Add(Track(UserInputService.InputChanged:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
                        if dragSV then
                            s = math.clamp((inp.Position.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
                            v = 1 - math.clamp((inp.Position.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
                            ApplyHSV()
                        elseif dragHue then
                            h = math.clamp((inp.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
                            ApplyHSV()
                        elseif dragAlpha and alphaTrack then
                            local amount = math.clamp((inp.Position.X - alphaTrack.AbsolutePosition.X) / math.max(alphaTrack.AbsoluteSize.X, 1), 0, 1)
                            transparency = 1 - amount
                            ApplyHSV()
                        end
                    end
                end)))

                ColorObj._Connections:Add(Track(UserInputService.InputEnded:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                        dragSV = false
                        dragHue = false
                        dragAlpha = false
                    end
                end)))

                hexBox.FocusLost:Connect(function()
                    local parsed = HexToColor(hexBox.Text)
                    if parsed then
                        ColorObj:SetValue(parsed)
                    else
                        hexBox.Text = ColorToHex(color)
                    end
                end)

                topRow.MouseButton1Click:Connect(function()
                    opened = not opened
                    pickerBody.Visible = opened
                    task.defer(SyncColumnsHeight)
                end)

                if cfg.Flag then
                    Uranium.Flags[cfg.Flag] = ColorObj
                end
                RegisterItem(wrap, title, ColorObj, { Flag = cfg.Flag, Title = title, Tooltip = cfg.Tooltip, Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu })
                return ColorObj
            end

            -- ================================================================
            -- CONTROL: RICH TEXT (SCRIPT INFORMATION)
            -- ================================================================
            function Section:AddRichText(cfg)
                cfg = cfg or {}
                local title = cfg.Title or ""
                local content = tostring(cfg.Content or "")
                local frame = Create("Frame", {
                    Name = "RichText_" .. (title ~= "" and title or "Content"),
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    BackgroundTransparency = 0.18,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 8, Parent = body,
                }, {
                    Create("UIPadding", {
                        PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
                        PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11),
                    }),
                    Create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
                })
                AddCorner(frame, 8)
                local stroke = AddStroke(frame, Uranium.Theme.ElementStroke, 1, 0.65)
                Uranium:_BindTheme(frame, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local titleLabel
                if title ~= "" then
                    titleLabel = Create("TextLabel", {
                        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16),
                        FontFace = Uranium.Fonts.Bold, Text = title,
                        TextColor3 = Uranium.Theme.TextPrimary, TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, Parent = frame,
                    })
                    Uranium:_BindTheme(titleLabel, "TextColor3", "TextPrimary")
                end
                local bodyLabel = Create("TextLabel", {
                    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, FontFace = Uranium.Fonts.Regular,
                    Text = content, RichText = cfg.RichText ~= false,
                    TextColor3 = Uranium.Theme.TextSecondary, TextSize = 11,
                    TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9, Parent = frame,
                })
                Uranium:_BindTheme(bodyLabel, "TextColor3", "TextSecondary")
                local obj = { Type = "RichText", Value = content }
                function obj:SetContent(nextContent)
                    content = tostring(nextContent or "")
                    obj.Value = content
                    bodyLabel.Text = content
                end
                function obj:SetRichText(enabled) bodyLabel.RichText = enabled == true end
                function obj:GetContent() return content end
                RegisterItem(frame, title .. " " .. content, obj, {
                    Title = title, Description = content, _TitleLabel = titleLabel, Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return obj
            end

            -- ================================================================
            -- CONTROL: PROGRESS / TELEMETRY BAR
            -- ================================================================
            function Section:AddProgress(cfg)
                cfg = cfg or {}
                local title = cfg.Title or "Progress"
                local max = cfg.Max or 100
                local val = math.clamp(cfg.Value or 0, 0, max)
                local suffix = cfg.Suffix or "%"
                local customColor = cfg.Color

                local frame = Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 32),
                    ZIndex = 8,
                    Parent = body,
                })

                local pTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, -60, 0, 16),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = frame,
                })
                Uranium:_BindTheme(pTitle, "TextColor3", "TextSecondary")

                local rightLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -60, 0, 0),
                    Size = UDim2.fromOffset(60, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = tostring(val) .. suffix,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 9,
                    Parent = frame,
                })
                Uranium:_BindTheme(rightLbl, "TextColor3", "TextPrimary")

                local track = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.fromOffset(0, 22),
                    Size = UDim2.new(1, 0, 0, 7),
                    ZIndex = 9,
                    Parent = frame,
                })
                AddCorner(track, 4)
                Uranium:_BindTheme(track, "BackgroundColor3", "InputBg")

                local fill = Create("Frame", {
                    BackgroundColor3 = customColor or Uranium.Theme.Accent,
                    Size = UDim2.new(val / math.max(max, 1), 0, 1, 0),
                    ZIndex = 10,
                    Parent = track,
                })
                AddCorner(fill, 4)
                if not customColor then
                    Uranium:_BindTheme(fill, "BackgroundColor3", "Accent")
                end

                local ProgObj = { Type = "Progress", Value = val }
                function ProgObj:SetValue(newVal, newMax)
                    local number = tonumber(newVal)
                    if not number then return false end
                    local previous = val
                    if newMax then max = newMax end
                    val = math.clamp(number, 0, max)
                    ProgObj.Value = val
                    Tween(fill, 0.2, { Size = UDim2.new(val / math.max(max, 1), 0, 1, 0) })
                    rightLbl.Text = tostring(RoundNumber(val, 1)) .. suffix
                    return previous ~= val
                end
                function ProgObj:GetValue() return val end

                RegisterItem(frame, title, ProgObj, { Title = title, _TitleLabel = pTitle })
                return ProgObj
            end

            -- ================================================================
            -- CONTROL: PARAGRAPH / LABEL / DIVIDER
            -- ================================================================
            function Section:AddParagraph(cfg)
                cfg = cfg or {}
                local pTitle = cfg.Title or "Info"
                local pContent = cfg.Content or ""

                local box = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 8,
                    Parent = body,
                }, {
                    Create("UIPadding", {
                        PaddingTop = UDim.new(0, 10),
                        PaddingBottom = UDim.new(0, 10),
                        PaddingLeft = UDim.new(0, 12),
                        PaddingRight = UDim.new(0, 12),
                    }),
                    Create("UIListLayout", {
                        Padding = UDim.new(0, 4),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    }),
                })
                AddCorner(box, 9)
                local bStroke = AddStroke(box, Uranium.Theme.CardStroke, 1)
                Uranium:_BindTheme(box, "BackgroundColor3", "InputBg")
                Uranium:_BindTheme(bStroke, "Color", "CardStroke")

                local tLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 16),
                    FontFace = Uranium.Fonts.Bold,
                    Text = pTitle,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = box,
                })
                Uranium:_BindTheme(tLbl, "TextColor3", "TextPrimary")

                local cLbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    FontFace = Uranium.Fonts.Regular,
                    Text = pContent,
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9,
                    Parent = box,
                })
                Uranium:_BindTheme(cLbl, "TextColor3", "TextSecondary")

                local PObj = {}
                function PObj:SetTitle(t) tLbl.Text = t end
                function PObj:SetContent(c) cLbl.Text = c end

                RegisterItem(box, pTitle .. " " .. pContent, PObj, { Title = pTitle, Description = pContent, _TitleLabel = tLbl, _DescriptionLabel = cLbl })
                return PObj
            end

            function Section:AddLabel(text)
                local lbl = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    FontFace = Uranium.Fonts.Regular,
                    Text = text or "",
                    TextColor3 = Uranium.Theme.TextSecondary,
                    TextSize = 12,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 8,
                    Parent = body,
                })
                Uranium:_BindTheme(lbl, "TextColor3", "TextSecondary")
                local LabelObj = {
                    SetText = function(_, t) lbl.Text = t end,
                    GetText = function() return lbl.Text end,
                }
                RegisterItem(lbl, text or "", LabelObj, { Title = text or "", _TitleLabel = lbl })
                return LabelObj
            end

            function Section:AddDivider()
                local div = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.CardStroke,
                    BackgroundTransparency = 0.4,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 1),
                    ZIndex = 8,
                    Parent = body,
                })
                Uranium:_BindTheme(div, "BackgroundColor3", "CardStroke")
                Section._Order += 1
                div.LayoutOrder = Section._Order
                task.defer(SyncColumnsHeight)
                return div
            end


            function Section:AddBlank(cfg)
                if type(cfg) == "number" then cfg = { Height = cfg } end
                cfg = cfg or {}
                local height = math.clamp(tonumber(cfg.Height or cfg.Size) or 8, 0, 256)
                local frame = Create("Frame", {
                    Name = "BlankSpace",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, height),
                    ZIndex = 8,
                    Parent = body,
                })
                local object = { Type = "Blank", Height = height }
                function object:SetHeight(nextHeight)
                    local number = tonumber(nextHeight)
                    if not number then return false end
                    height = math.clamp(number, 0, 256)
                    object.Height = height
                    frame.Size = UDim2.new(1, 0, 0, height)
                    task.defer(SyncColumnsHeight)
                    return true
                end
                function object:GetHeight() return height end
                RegisterItem(frame, "", object, {
                    Title = cfg.Title or " ",
                    Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency,
                    DependencyOptions = cfg.DependencyOptions,
                })
                return object
            end

            function Section:AddSpacer(cfg)
                return self:AddBlank(cfg)
            end

            -- ====================================================================
            -- COMPOSITION / BUILDING BLOCKS
            -- All builders are opt-in. A new Window contains no prebuilt controls.
            -- ====================================================================

            function Section:AddCheckbox(cfg)
                -- Alias retains Toggle type and existing SaveManager compatibility.
                return self:AddToggle(cfg or {})
            end

            AttachNestedBuilders = function(containerObject, contentFrame, searchOwner)
                if type(containerObject) ~= "table" or not contentFrame then return containerObject end
                if containerObject._NestedBuildersAttached then return containerObject end

                containerObject._NestedBuildersAttached = true
                containerObject._Children = containerObject._Children or {}
                containerObject._SearchOwner = searchOwner or containerObject

                local function appendSearch(text)
                    text = string.lower(tostring(text or ""))
                    if text == "" then return end
                    local owner = containerObject._SearchOwner or containerObject
                    if owner._RegisteredItem then
                        owner._RegisteredItem.SearchText = (owner._RegisteredItem.SearchText or "") .. " " .. text
                    elseif owner ~= containerObject and type(owner._AppendSearch) == "function" then
                        owner:_AppendSearch(text)
                    end
                    local parent = containerObject._ParentContainer
                    if parent and parent ~= owner and type(parent._AppendSearch) == "function" then
                        parent:_AppendSearch(text)
                    end
                end

                if not containerObject._AppendSearch then
                    function containerObject:_AppendSearch(text)
                        local owner = self._SearchOwner or self
                        if owner._RegisteredItem then
                            owner._RegisteredItem.SearchText = (owner._RegisteredItem.SearchText or "") .. " " .. string.lower(tostring(text or ""))
                        elseif owner ~= self and type(owner._AppendSearch) == "function" then
                            owner:_AppendSearch(text)
                        end
                        local parent = self._ParentContainer
                        if parent and parent ~= owner and type(parent._AppendSearch) == "function" then
                            parent:_AppendSearch(text)
                        end
                    end
                end

                local function searchTextFor(methodName, args)
                    if methodName == "AddLabel" then return tostring(args[1] or "") end
                    if methodName == "AddCustom" then
                        local config = type(args[2]) == "table" and args[2] or {}
                        return tostring(args[1] or "") .. " " .. tostring(config.Title or "")
                    end
                    local config = type(args[1]) == "table" and args[1] or {}
                    return table.concat({
                        tostring(config.Title or ""),
                        tostring(config.Description or ""),
                        tostring(config.Subtitle or ""),
                        tostring(config.Placeholder or ""),
                    }, " ")
                end

                local function destroyChild(child)
                    if typeof(child) == "Instance" then
                        if child.Parent then child:Destroy() end
                    elseif type(child) == "table" and type(child.Destroy) == "function" then
                        pcall(function() child:Destroy() end)
                    end
                end

                local function isContainerDisabled(container)
                    if type(container) ~= "table" then return false end
                    return container._ContainerDisabled == true
                        or container.Disabled == true
                        or container._ManualDisabled == true
                end

                local function applyInheritedDisabled(child, disabled)
                    if type(child) == "table" and type(child.SetDisabled) == "function" then
                        child:SetDisabled(disabled == true, true)
                        return
                    end
                    local frame = typeof(child) == "Instance" and child
                        or (type(child) == "table" and (child._Frame or child.Frame or child._ContainerFrame))
                    if frame and typeof(frame) == "Instance" and frame:IsA("GuiObject") then
                        local isDisabled = disabled == true
                        if frame:IsA("GuiButton") or frame:IsA("TextBox") then
                            frame.Active = not isDisabled
                            frame.Selectable = not isDisabled
                            if frame:IsA("GuiButton") then frame.AutoButtonColor = not isDisabled end
                        end
                        for _, node in ipairs(frame:GetDescendants()) do
                            if node:IsA("GuiButton") or node:IsA("TextBox") then
                                node.Active = not isDisabled
                                node.Selectable = not isDisabled
                                if node:IsA("GuiButton") then node.AutoButtonColor = not isDisabled end
                            end
                        end
                        frame:SetAttribute("UraniumDisabled", isDisabled)
                    end
                end

                local function resizeHorizontalChildren()
                    if containerObject._Layout ~= "Horizontal" then return end
                    local frames = {}
                    for _, child in ipairs(containerObject._Children) do
                        local frame = typeof(child) == "Instance" and child
                            or (type(child) == "table" and (child._Frame or child.Frame or child._ContainerFrame))
                        if frame and frame.Parent == contentFrame then table.insert(frames, frame) end
                    end
                    local count = #frames
                    if count == 0 then return end
                    local gap = containerObject._Gap or 8
                    for _, frame in ipairs(frames) do
                        local oldSize = frame.Size
                        frame.Size = UDim2.new(1 / count, -(gap * (count - 1) / count), oldSize.Y.Scale, oldSize.Y.Offset)
                    end
                end

                -- Existing groupbox/collapsible builders are wrapped too. They keep
                -- their own child registration; this wrapper only applies inherited
                -- disabled state to controls added after the parent was disabled.
                if not containerObject._NestedExistingWrapped then
                    containerObject._NestedExistingWrapped = true
                    local existingBuilders = {}
                    for methodName, method in pairs(containerObject) do
                        if type(method) == "function" and string.sub(methodName, 1, 3) == "Add" then
                            existingBuilders[methodName] = method
                        end
                    end
                    for methodName, method in pairs(existingBuilders) do
                        local capturedName = methodName
                        local capturedMethod = method
                        containerObject[capturedName] = function(self, ...)
                            if self._Destroyed then return nil end
                            local result = capturedMethod(self, ...)
                            if result ~= nil then
                                applyInheritedDisabled(result, isContainerDisabled(self))
                                resizeHorizontalChildren()
                            end
                            return result
                        end
                    end
                end

                -- Reuse the public Section API so nested controls have the same
                -- flags, callbacks, dependencies, lifecycle, search and theme support.
                for methodName, method in pairs(Section) do
                    if type(method) == "function"
                        and string.sub(methodName, 1, 3) == "Add"
                        and containerObject[methodName] == nil then
                        local capturedName = methodName
                        local capturedMethod = method
                        containerObject[capturedName] = function(self, ...)
                            if self._Destroyed then return nil end
                            local args = table.pack(...)
                            local previousBody = body
                            body = contentFrame
                            local ok, result = pcall(capturedMethod, Section, table.unpack(args, 1, args.n))
                            body = previousBody
                            if not ok then error(result, 2) end
                            if result ~= nil then
                                local alreadyTracked = false
                                for _, child in ipairs(self._Children) do
                                    if child == result then alreadyTracked = true break end
                                end
                                if not alreadyTracked then table.insert(self._Children, result) end
                                if type(result) == "table" and result ~= self then
                                    result._ParentContainer = self
                                end
                                applyInheritedDisabled(result, isContainerDisabled(self))
                                appendSearch(searchTextFor(capturedName, args))
                                resizeHorizontalChildren()
                            end
                            return result
                        end
                    end
                end

                -- Groupbox and Tabbox own a shared child collection already.
                -- Other containers wrap their generic Destroy with child cleanup.
                if type(containerObject.SetDisabled) == "function" and not containerObject._NestedDisabledWrapped then
                    containerObject._NestedDisabledWrapped = true
                    local previousSetDisabled = containerObject.SetDisabled
                    containerObject.SetDisabled = function(self, state, inherited)
                        local result = previousSetDisabled(self, state, inherited)
                        -- Keep an explicit container-level state instead of relying
                        -- only on a generic component field. New children may be
                        -- created long after the initial Disabled config was applied.
                        self._ContainerDisabled = self.Disabled == true
                            or self._ManualDisabled == true
                            or self._ParentDisabled == true
                        local effectiveDisabled = isContainerDisabled(self)
                        for _, child in ipairs(self._Children or {}) do
                            applyInheritedDisabled(child, effectiveDisabled)
                        end
                        return result
                    end
                end

                if not containerObject._ManagesChildren then
                    local previousDestroy = containerObject.Destroy
                    function containerObject:Destroy()
                        if self._Destroyed then return end
                        for index = #self._Children, 1, -1 do
                            destroyChild(self._Children[index])
                        end
                        table.clear(self._Children)
                        if previousDestroy then
                            previousDestroy(self)
                        elseif self._Frame and self._Frame.Parent then
                            self._Frame:Destroy()
                        end
                    end
                end
                return containerObject
            end

            function Section:AddContainer(cfg)
                cfg = cfg or {}
                local layoutMode = string.lower(tostring(cfg.Layout or "Vertical"))
                if layoutMode ~= "vertical" and layoutMode ~= "horizontal" and layoutMode ~= "grid" then
                    layoutMode = "vertical"
                end
                local columns = math.clamp(math.floor(tonumber(cfg.Columns) or 2), 1, 6)
                local gap = math.clamp(tonumber(cfg.Gap) or 8, 0, 32)
                local padding = math.clamp(tonumber(cfg.Padding) or 0, 0, 32)
                local isCard = cfg.Style == "Card" or cfg.Card == true
                local title = tostring(cfg.Title or "")
                local description = tostring(cfg.Description or "")
                local frame = Create("Frame", {
                    Name = "Container_" .. (title ~= "" and title or layoutMode),
                    BackgroundColor3 = isCard and Uranium.Theme.CardBg or Uranium.Theme.ElementBg,
                    BackgroundTransparency = isCard and 0.08 or 1,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ClipsDescendants = false,
                    ZIndex = 8,
                    Parent = body,
                })
                if isCard then
                    AddCorner(frame, tonumber(cfg.CornerRadius) or 10)
                    local stroke = AddStroke(frame, Uranium.Theme.CardStroke, 1, 0.35)
                    Uranium:_BindTheme(frame, "BackgroundColor3", "CardBg")
                    Uranium:_BindTheme(stroke, "Color", "CardStroke")
                end

                local headerHeight = (title ~= "" or description ~= "" or cfg.Icon) and (description ~= "" and 42 or 24) or 0
                local titleLabel, descriptionLabel
                if headerHeight > 0 then
                    local header = Create("Frame", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(padding + 10, padding + 6),
                        Size = UDim2.new(1, -(padding + 20), 0, headerHeight),
                        ZIndex = 9,
                        Parent = frame,
                    })
                    local titleX = 0
                    if cfg.Icon then
                        local icon = Create("ImageLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.fromOffset(0, description ~= "" and 4 or 4),
                            Size = UDim2.fromOffset(16, 16),
                            ZIndex = 10,
                            Parent = header,
                        })
                        ApplyIcon(icon, cfg.Icon, Uranium.Theme.Accent)
                        Uranium:_BindTheme(icon, "ImageColor3", "Accent")
                        titleX = 24
                    end
                    if title ~= "" then
                        titleLabel = Create("TextLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.fromOffset(titleX, 0),
                            Size = UDim2.new(1, -titleX, 0, 18),
                            FontFace = Uranium.Fonts.Bold,
                            Text = title,
                            TextColor3 = Uranium.Theme.TextPrimary,
                            TextSize = 12,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            TextTruncate = Enum.TextTruncate.AtEnd,
                            ZIndex = 10,
                            Parent = header,
                        })
                        Uranium:_BindTheme(titleLabel, "TextColor3", "TextPrimary")
                    end
                    if description ~= "" then
                        descriptionLabel = Create("TextLabel", {
                            BackgroundTransparency = 1,
                            Position = UDim2.fromOffset(titleX, 19),
                            Size = UDim2.new(1, -titleX, 0, 16),
                            FontFace = Uranium.Fonts.Regular,
                            Text = description,
                            TextColor3 = Uranium.Theme.TextMuted,
                            TextSize = 10,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            TextTruncate = Enum.TextTruncate.AtEnd,
                            ZIndex = 10,
                            Parent = header,
                        })
                        Uranium:_BindTheme(descriptionLabel, "TextColor3", "TextMuted")
                    end
                end

                local contentTop = headerHeight > 0 and (padding + headerHeight + 10) or padding
                local content = Create("Frame", {
                    Name = "Content",
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(padding + 10, contentTop),
                    Size = UDim2.new(1, -(padding + 20), 0, 0),
                    AutomaticSize = layoutMode == "grid" and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
                    ZIndex = 9,
                    Parent = frame,
                }, {
                    Create("UIPadding", { PaddingBottom = UDim.new(0, padding + 8) }),
                })

                local layoutObject
                if layoutMode == "grid" then
                    layoutObject = Create("UIGridLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        FillDirectionMaxCells = columns,
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        CellPadding = UDim2.fromOffset(gap, gap),
                        CellSize = UDim2.new(1 / columns, -(gap * (columns - 1) / columns), 0, math.max(36, tonumber(cfg.CellHeight) or 56)),
                        Parent = content,
                    })
                    layoutObject:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                        if content.Parent then
                            content.Size = UDim2.new(1, 0, 0, layoutObject.AbsoluteContentSize.Y + padding + 8)
                            task.defer(SyncColumnsHeight)
                        end
                    end)
                else
                    layoutObject = Create("UIListLayout", {
                        FillDirection = layoutMode == "horizontal" and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
                        HorizontalAlignment = Enum.HorizontalAlignment.Left,
                        VerticalAlignment = Enum.VerticalAlignment.Top,
                        Padding = UDim.new(0, gap),
                        SortOrder = Enum.SortOrder.LayoutOrder,
                    })
                    layoutObject.Parent = content
                end

                local object = {
                    Type = "Container",
                    Layout = layoutMode == "horizontal" and "Horizontal" or (layoutMode == "grid" and "Grid" or "Vertical"),
                    Columns = columns,
                    _Layout = layoutMode == "horizontal" and "Horizontal" or (layoutMode == "grid" and "Grid" or "Vertical"),
                    _Gap = gap,
                    _Frame = frame,
                    _Content = content,
                    _Children = {},
                    _ContainerDisabled = cfg.Disabled == true,
                    Disabled = cfg.Disabled == true,
                    _ManualDisabled = cfg.Disabled == true,
                    _Section = Section,
                    _Window = Window,
                    _TitleLabel = titleLabel,
                    _DescriptionLabel = descriptionLabel,
                }

                function object:SetColumns(nextColumns)
                    columns = math.clamp(math.floor(tonumber(nextColumns) or 2), 1, 6)
                    object.Columns = columns
                    if layoutMode == "grid" and layoutObject then
                        layoutObject.FillDirectionMaxCells = columns
                        layoutObject.CellSize = UDim2.new(1 / columns, -(gap * (columns - 1) / columns), 0, math.max(36, tonumber(cfg.CellHeight) or 56))
                    end
                    return columns
                end

                function object:SetSpacing(nextGap)
                    gap = math.clamp(tonumber(nextGap) or 8, 0, 32)
                    object._Gap = gap
                    if layoutMode == "grid" and layoutObject then
                        layoutObject.CellPadding = UDim2.fromOffset(gap, gap)
                        object:SetColumns(columns)
                    elseif layoutObject then
                        layoutObject.Padding = UDim.new(0, gap)
                    end
                    return gap
                end

                local registered = RegisterItem(frame, title .. " " .. description, object, {
                    Title = title,
                    Description = description,
                    _TitleLabel = titleLabel,
                    _DescriptionLabel = descriptionLabel,
                    Visible = cfg.Visible,
                    Disabled = cfg.Disabled,
                    Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency,
                    DependencyOptions = cfg.DependencyOptions,
                    ContextMenu = cfg.ContextMenu,
                })
                object._RegisteredItem = registered
                if AttachNestedBuilders then AttachNestedBuilders(object, content, object) end
                return object
            end

            function Section:AddCard(cfg)
                cfg = table.clone(cfg or {})
                cfg.Style = "Card"
                cfg.Layout = cfg.Layout or "Vertical"
                return self:AddContainer(cfg)
            end

            function Section:AddRow(cfg)
                cfg = table.clone(cfg or {})
                cfg.Layout = "Horizontal"
                return self:AddContainer(cfg)
            end

            function Section:AddGrid(cfg)
                cfg = table.clone(cfg or {})
                cfg.Layout = "Grid"
                return self:AddContainer(cfg)
            end

            function Section:AddStack(cfg)
                cfg = table.clone(cfg or {})
                cfg.Layout = "Vertical"
                return self:AddContainer(cfg)
            end

            function Section:AddDependencyBox(cfg)
                cfg = table.clone(cfg or {})
                cfg.Style = cfg.Style or "Card"
                return self:AddContainer(cfg)
            end

            function Section:AddDependencyGroupbox(cfg)
                cfg = table.clone(cfg or {})
                cfg.Style = cfg.Style or "Card"
                return self:AddContainer(cfg)
            end

            function Section:AddBadge(cfg)
                cfg = cfg or {}
                local text = tostring(cfg.Text or cfg.Title or "Badge")
                local variants = {
                    Accent = Uranium.Theme.AccentDark,
                    Success = Uranium.Theme.Positive or Color3.fromRGB(34, 96, 65),
                    Warning = Uranium.Theme.Warning or Color3.fromRGB(120, 84, 28),
                    Danger = Uranium.Theme.Negative or Color3.fromRGB(115, 42, 42),
                    Neutral = Uranium.Theme.ElementBg,
                }
                local color = typeof(cfg.Color) == "Color3" and cfg.Color or variants[cfg.Variant or "Neutral"] or variants.Neutral
                local frame = Create("Frame", {
                    Name = "Badge_" .. text,
                    BackgroundColor3 = color,
                    Size = UDim2.new(0, 0, 0, 24),
                    AutomaticSize = Enum.AutomaticSize.X,
                    ZIndex = 8,
                    Parent = body,
                }, {
                    Create("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }),
                })
                AddCorner(frame, 7)
                local label = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    FontFace = Uranium.Fonts.Bold,
                    Text = text,
                    TextColor3 = Color3.fromRGB(236, 240, 236),
                    TextSize = 10,
                    ZIndex = 9,
                    Parent = frame,
                })
                local object = { Type = "Badge", Value = text, Variant = cfg.Variant or "Neutral" }
                function object:SetText(nextText)
                    text = tostring(nextText or "")
                    object.Value = text
                    label.Text = text
                end
                function object:GetText() return text end
                function object:SetColor(nextColor)
                    if typeof(nextColor) ~= "Color3" then return false end
                    color = nextColor
                    frame.BackgroundColor3 = color
                    return true
                end
                RegisterItem(frame, text, object, {
                    Title = text, _TitleLabel = label, Tooltip = cfg.Tooltip,
                    Dependency = cfg.Dependency, DependencyOptions = cfg.DependencyOptions,
                    ContextMenu = cfg.ContextMenu,
                })
                return object
            end

            function Section:AddEmptyState(cfg)
                cfg = cfg or {}
                local title = tostring(cfg.Title or "Nothing here yet")
                local description = tostring(cfg.Description or "There is no content to display.")
                local frame = Create("Frame", {
                    Name = "EmptyState",
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.72,
                    Size = UDim2.new(1, 0, 0, 132),
                    ZIndex = 8,
                    Parent = body,
                })
                AddCorner(frame, 10)
                local stroke = AddStroke(frame, Uranium.Theme.ElementStroke, 1, 0.65)
                Uranium:_BindTheme(frame, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local icon = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0.5, -9, 0, 14),
                    Size = UDim2.fromOffset(18, 18),
                    ZIndex = 9,
                    Parent = frame,
                })
                ApplyIcon(icon, cfg.Icon or "inbox", Uranium.Theme.TextMuted)
                Uranium:_BindTheme(icon, "ImageColor3", "TextMuted")
                local titleLabel = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(10, 39),
                    Size = UDim2.new(1, -20, 0, 19),
                    FontFace = Uranium.Fonts.Bold,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    ZIndex = 9,
                    Parent = frame,
                })
                Uranium:_BindTheme(titleLabel, "TextColor3", "TextPrimary")
                local descriptionLabel = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(14, 59),
                    Size = UDim2.new(1, -28, 0, 28),
                    FontFace = Uranium.Fonts.Regular,
                    Text = description,
                    TextColor3 = Uranium.Theme.TextMuted,
                    TextSize = 10,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    ZIndex = 9,
                    Parent = frame,
                })
                Uranium:_BindTheme(descriptionLabel, "TextColor3", "TextMuted")
                local object = { Type = "EmptyState", Value = false }
                function object:SetTitle(value) titleLabel.Text = tostring(value or "") end
                function object:SetDescription(value) descriptionLabel.Text = tostring(value or "") end
                function object:SetIcon(value) ApplyIcon(icon, value, Uranium.Theme.TextMuted) end
                RegisterItem(frame, title .. " " .. description, object, {
                    Title = title, Description = description,
                    _TitleLabel = titleLabel, _DescriptionLabel = descriptionLabel,
                    Tooltip = cfg.Tooltip, Dependency = cfg.Dependency,
                    DependencyOptions = cfg.DependencyOptions,
                })
                return object
            end

            function Section:AddKeyBox(cfg)
                cfg = cfg or {}
                local title = tostring(cfg.Title or "Key")
                local value = tostring(cfg.Default or "")
                local callback = cfg.Callback
                local maxLength = tonumber(cfg.MaxLength)
                if maxLength then maxLength = math.max(0, math.floor(maxLength)) end
                local frame = Create("Frame", {
                    Name = "KeyBox_" .. title,
                    BackgroundColor3 = Uranium.Theme.ElementBg,
                    BackgroundTransparency = 0.55,
                    Size = UDim2.new(1, 0, 0, 40),
                    ZIndex = 8, Parent = body,
                })
                AddCorner(frame, 9)
                local stroke = AddStroke(frame, Uranium.Theme.ElementStroke, 1, 0.55)
                Uranium:_BindTheme(frame, "BackgroundColor3", "ElementBg")
                Uranium:_BindTheme(stroke, "Color", "ElementStroke")
                local titleLabel = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(0.36, -12, 1, 0),
                    FontFace = Uranium.Fonts.Medium,
                    Text = title,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 9, Parent = frame,
                })
                Uranium:_BindTheme(titleLabel, "TextColor3", "TextPrimary")
                local field = Create("Frame", {
                    BackgroundColor3 = Uranium.Theme.InputBg,
                    Position = UDim2.new(0.36, 0, 0.5, -13),
                    Size = UDim2.new(0.64, -84, 0, 26),
                    ZIndex = 9, Parent = frame,
                })
                AddCorner(field, 7)
                Uranium:_BindTheme(field, "BackgroundColor3", "InputBg")
                local input = Create("TextBox", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(8, 0),
                    Size = UDim2.new(1, -16, 1, 0),
                    FontFace = Uranium.Fonts.Regular,
                    Text = value,
                    PlaceholderText = cfg.Placeholder or "Enter key...",
                    PlaceholderColor3 = Uranium.Theme.TextMuted,
                    TextColor3 = Uranium.Theme.TextPrimary,
                    TextSize = 11,
                    ClearTextOnFocus = cfg.ClearTextOnFocus == true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 10, Parent = field,
                })
                Uranium:_BindTheme(input, "TextColor3", "TextPrimary")
                local submit = Create("TextButton", {
                    BackgroundColor3 = Uranium.Theme.AccentDark,
                    Position = UDim2.new(1, -72, 0.5, -12),
                    Size = UDim2.fromOffset(60, 24),
                    Text = tostring(cfg.SubmitText or "Submit"),
                    FontFace = Uranium.Fonts.Bold,
                    TextColor3 = Uranium.Theme.Accent,
                    TextSize = 10,
                    AutoButtonColor = false,
                    ZIndex = 9, Parent = frame,
                })
                AddCorner(submit, 7)
                Uranium:_BindTheme(submit, "BackgroundColor3", "AccentDark")
                Uranium:_BindTheme(submit, "TextColor3", "Accent")
                local object = { Type = "Input", Value = value }
                local updating = false
                local function limit(text)
                    text = tostring(text or "")
                    if maxLength and #text > maxLength then return string.sub(text, 1, maxLength) end
                    return text
                end
                local function setValue(nextValue, silent)
                    local previous = value
                    value = limit(nextValue)
                    object.Value = value
                    updating = true
                    input.Text = value
                    updating = false
                    if not silent and not ValuesEqual(previous, value) then object:NotifyChanged(value, previous) end
                end
                function object:SetValue(nextValue, silent) setValue(nextValue, silent) end
                function object:GetValue() return value end
                function object:Submit()
                    local valid, message = Uranium.Validation.Validate(value, cfg.Validation or {})
                    if valid and type(cfg.VerifyValue) == "function" then
                        local ok, accepted, reason = pcall(cfg.VerifyValue, value)
                        valid = ok and accepted ~= false
                        if not valid then message = tostring(reason or (ok and "Value was rejected" or accepted)) end
                    end
                    if not valid then
                        if type(cfg.OnValidationFailed) == "function" then
                            Uranium:SafeCallback("KeyBox.Validation:" .. title, cfg.OnValidationFailed, value, message)
                        end
                        return false, message
                    end
                    if callback then Uranium:SafeCallback("KeyBox:" .. title, callback, value) end
                    if cfg.ClearOnSubmit == true then setValue("", true) end
                    return true
                end
                input:GetPropertyChangedSignal("Text"):Connect(function()
                    if updating then return end
                    local nextValue = limit(input.Text)
                    if nextValue ~= input.Text then
                        updating = true
                        input.Text = nextValue
                        updating = false
                    end
                    local previous = value
                    value = nextValue
                    object.Value = value
                    if not ValuesEqual(previous, value) then object:NotifyChanged(value, previous) end
                end)
                submit.MouseButton1Click:Connect(function() object:Submit() end)
                RegisterItem(frame, title .. " " .. tostring(cfg.Placeholder or ""), object, {
                    Flag = cfg.Flag, Title = title, _TitleLabel = titleLabel,
                    Tooltip = cfg.Tooltip, Dependency = cfg.Dependency,
                    DependencyOptions = cfg.DependencyOptions, ContextMenu = cfg.ContextMenu,
                })
                return object
            end

            return Section
        end

        function Tab:Select()
            if Window._Unloaded then return false end
            SelectTab(self)
            return true
        end
        function Tab:SetVisible(state)
            self._ManualVisible = state == true
            Window:_Emit("TabVisibilityChanged", self, state == true)
            if self._Button then self._Button.Visible = state == true end
            if self._Page then self._Page.Visible = state == true and Window._ActiveTab == self end
        end
        function Tab:SetTitle(text)
            self._Name = tostring(text or "")
            self._PageTitle = self._Name
            if self._Label then self._Label.Text = self._Name end
            if Window._ActiveTab == self then PageTitle.Text = self._PageTitle end
            return true
        end
        function Tab:SetIcon(iconName)
            if not self._Icon then return false end
            ApplyIcon(self._Icon, iconName, Uranium.Theme.TextMuted)
            self.Icon = iconName
            return true
        end
        function Tab:SetOrder(order)
            local nextOrder = tonumber(order)
            if not nextOrder then return false end
            self._Order = math.max(1, math.floor(nextOrder))
            if self._Button then self._Button.LayoutOrder = self._Order end
            return true
        end
        function Tab:GetOrder()
            return self._Button and self._Button.LayoutOrder or self._Order
        end
        function Tab:Destroy()
            for index = #self._Sections, 1, -1 do self._Sections[index]:Destroy() end
            if self._Button and self._Button.Parent then self._Button:Destroy() end
            if self._Page and self._Page.Parent then self._Page:Destroy() end
            for index = #Window._Tabs, 1, -1 do
                if Window._Tabs[index] == self then table.remove(Window._Tabs, index) break end
            end
            if Window._ActiveTab == self then
                Window._ActiveTab = nil
                local nextTab = Window._Tabs[1]
                if nextTab then SelectTab(nextTab) end
            end
        end

        table.insert(Window._Tabs, Tab)
        if #Window._Tabs == 1 then
            SelectTab(Tab)
        end

        return Tab
    end

    function Window:CreateCategory(name)
        name = name or "Main"
        if Window._Categories[name] then
            return Window._Categories[name]
        end

        Window._CategoryOrder += 1

        local catWrap = Create("Frame", {
            Name = "Category_" .. name,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = Window._CategoryOrder,
            ZIndex = 6,
            Parent = SidebarScroll,
        }, {
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                Padding = UDim.new(0, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        local headerLbl = Create("TextLabel", {
            Name = "Header",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 22),
            FontFace = Uranium.Fonts.Medium,
            Text = name,
            TextColor3 = Uranium.Theme.TextMuted,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = not sidebarCollapsed,
            LayoutOrder = 0,
            ZIndex = 7,
            Parent = catWrap,
        }, {
            Create("UIPadding", {
                PaddingLeft = UDim.new(0, 8),
                PaddingTop = UDim.new(0, 6),
            }),
        })
        Uranium:_BindTheme(headerLbl, "TextColor3", "TextMuted")

        local tabsHolder = Create("Frame", {
            Name = "Tabs",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 1,
            ZIndex = 6,
            Parent = catWrap,
        }, {
            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                Padding = UDim.new(0, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        local Category = {
            _Frame = catWrap,
            _Name = name,
            _HeaderLabel = headerLbl,
            _TabsHolder = tabsHolder,
        }

        function Category:CreateTab(tabConfig)
            return CreateTabInternal(Category, tabConfig)
        end
        function Category:SetVisible(state)
            self._ManualVisible = state == true
            Window:_Emit("CategoryVisibilityChanged", self, state == true)
            if self._Frame then self._Frame.Visible = state == true end
        end
        function Category:SetTitle(text)
            local previousName = self._Name
            self._Name = tostring(text or "")
            if self._HeaderLabel then self._HeaderLabel.Text = self._Name end
            if Window._Categories[previousName] == self then Window._Categories[previousName] = nil end
            Window._Categories[self._Name] = self
        end
        function Category:Destroy()
            for index = #Window._Tabs, 1, -1 do
                local tab = Window._Tabs[index]
                if tab._Category == self then tab:Destroy() end
            end
            if self._Frame and self._Frame.Parent then self._Frame:Destroy() end
            Window._Categories[self._Name] = nil
        end

        Window._Categories[name] = Category
        return Category
    end

    function Window:CreateTab(tabConfig)
        tabConfig = tabConfig or {}
        local cat = Window:CreateCategory(tabConfig.Category or "Main")
        return cat:CreateTab(tabConfig)
    end

    GlobalEnv.__URANIUM_ACTIVE = Window
    return Window
end

return Uranium
