-- Lightweight WoW 1.60.1 / Lua 5.1 API mock for unit testing TrackpadSteer

local MockWoW = {}

local function makeFrame(name, parent, opts)
    opts = opts or {}
    local f = {
        _name = name,
        _parent = parent,
        _shown = opts.shown or false,
        _forbidden = opts.forbidden or false,
        _events = {},
        _scripts = {},
        _scale = opts.scale or 1,
        _text = "",
    }

    function f:GetName()
        if self._forbidden then
            error("Attempted to call GetName on a forbidden frame")
        end
        return self._name
    end

    function f:GetParent()
        if self._forbidden then
            error("Attempted to call GetParent on a forbidden frame")
        end
        return self._parent
    end

    function f:IsForbidden()
        return self._forbidden
    end

    function f:Show()
        self._shown = true
    end

    function f:Hide()
        self._shown = false
    end

    function f:IsShown()
        return self._shown
    end

    f.SetSize = function() end
    f.SetPoint = function() end
    f.SetFrameStrata = function() end

    function f:GetEffectiveScale()
        return self._scale
    end

    function f:RegisterEvent(event)
        self._events[event] = true
    end

    function f:SetScript(scriptType, handler)
        self._scripts[scriptType] = handler
    end

    function f:GetScript(scriptType)
        return self._scripts[scriptType]
    end

    f.CreateTexture = function()
        return {
            SetAllPoints = function() end,
            SetColorTexture = function() end,
            SetSize = function() end,
            SetPoint = function() end,
        }
    end

    f.CreateFontString = function()
        local fs = { _text = "" }
        fs.SetPoint = function() end
        function fs:SetText(txt)
            self._text = txt
            f._text = txt
        end
        function fs:GetText()
            return self._text
        end
        return fs
    end

    return f
end

function MockWoW.create(opts)
    opts = opts or {}

    local env = {
        frames = {},
        allFrames = {},
        chatMessages = {},
        mouselooking = false,
        mouselookStarts = 0,
        mouselookStops = 0,
        now = 100.0,
        cursorX = 500,
        cursorY = 500,
        cursorInfo = nil,
        spellTargeting = false,
        mouseButtonDown = false,
        keyboardFocus = nil,
        inCombat = false,
        modifiers = {
            LSHIFT = false,
            RSHIFT = false,
            LALT = false,
            RALT = false,
            LCTRL = false,
            RCTRL = false,
        },
        cvars = {
            cameraYawMoveSpeed = "180",
            cameraPitchMoveSpeed = "90",
            mouseInvertPitch = false,
        },
        bindings = {
            JUMP = { "SPACE", nil },
            MOVEBACKWARD = { "S", "DOWN" },
        },
        bindingActions = {
            ["S"] = "MOVEBACKWARD",
            ["M"] = "TOGGLEWORLDMAP",
            ["R"] = "REPLY",
            ["Z"] = "TOGGLESHEATH",
            ["SHIFT-SPACE"] = "TOGGLEWORLDSTATESCORES",
            ["SHIFT-M"] = "TOGGLEBATTLEFIELDMINIMAP",
            ["CTRL-S"] = "TOGGLESOUND",
            ["CTRL-M"] = "TOGGLEMUSIC",
            ["CTRL-R"] = "TOGGLEFPS",
            ["ALT-Z"] = "TOGGLEUI",
        },
        overrides = {},
        uiPanels = {},
        viewState = {
            left = nil,
            right = nil,
            up = nil,
            down = nil,
        },
        viewEvents = {},
        cameraFlips = {},
        settings = {
            categories = {},
            registeredCategories = {},
            controls = {},
            buttons = {},
            byVar = {},
            notified = {},
            openedCategoryID = nil,
        },
    }

    -- Core WoW globals
    UIParent = makeFrame("UIParent", nil, { shown = true, scale = opts.uiScale or 1 })
    WorldFrame = makeFrame("WorldFrame", nil, { shown = true })
    env.mouseFoci = { WorldFrame }

    GameMenuFrame = makeFrame("GameMenuFrame", UIParent)
    SettingsPanel = makeFrame("SettingsPanel", UIParent)
    InterfaceOptionsFrame = makeFrame("InterfaceOptionsFrame", UIParent)
    KeyBindingFrame = makeFrame("KeyBindingFrame", UIParent)
    WorldMapFrame = makeFrame("WorldMapFrame", UIParent)
    LootFrame = makeFrame("LootFrame", UIParent)
    CinematicFrame = makeFrame("CinematicFrame", UIParent)
    MovieFrame = makeFrame("MovieFrame", UIParent)
    ContainerFrameCombinedBags = makeFrame("ContainerFrameCombinedBags", UIParent)
    NUM_CONTAINER_FRAMES = 4
    STATICPOPUP_NUMDIALOGS = 4

    for i = 1, NUM_CONTAINER_FRAMES do
        _G["ContainerFrame" .. i] = makeFrame("ContainerFrame" .. i, UIParent)
    end
    for i = 1, STATICPOPUP_NUMDIALOGS do
        _G["StaticPopup" .. i] = makeFrame("StaticPopup" .. i, UIParent)
    end

    DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, msg)
            env.chatMessages[#env.chatMessages + 1] = msg
        end,
    }

    function wipe(tbl)
        for k in pairs(tbl) do
            tbl[k] = nil
        end
        return tbl
    end

    function GetTime()
        return env.now
    end

    SlashCmdList = {}
    TrackpadSteerDB = opts.savedDB

    function CreateFrame(_, name, parent)
        local f = makeFrame(name, parent, { shown = true })
        env.allFrames[#env.allFrames + 1] = f
        if name then
            env.frames[name] = f
            _G[name] = f
        end
        return f
    end

    function MouselookStart()
        env.mouselooking = true
        env.mouselookStarts = env.mouselookStarts + 1
    end

    function MouselookStop()
        env.mouselooking = false
        env.mouselookStops = env.mouselookStops + 1
    end

    function IsMouselooking()
        return env.mouselooking
    end

    function MoveViewLeftStart(speed)
        env.viewState.left = speed or 1.0
        env.viewEvents[#env.viewEvents + 1] = { "LEFT_START", env.viewState.left }
    end

    function MoveViewLeftStop()
        env.viewState.left = nil
        env.viewEvents[#env.viewEvents + 1] = { "LEFT_STOP" }
    end

    function MoveViewRightStart(speed)
        env.viewState.right = speed or 1.0
        env.viewEvents[#env.viewEvents + 1] = { "RIGHT_START", env.viewState.right }
    end

    function MoveViewRightStop()
        env.viewState.right = nil
        env.viewEvents[#env.viewEvents + 1] = { "RIGHT_STOP" }
    end

    function MoveViewUpStart(speed)
        env.viewState.up = speed or 1.0
        env.viewEvents[#env.viewEvents + 1] = { "UP_START", env.viewState.up }
    end

    function MoveViewUpStop()
        env.viewState.up = nil
        env.viewEvents[#env.viewEvents + 1] = { "UP_STOP" }
    end

    function MoveViewDownStart(speed)
        env.viewState.down = speed or 1.0
        env.viewEvents[#env.viewEvents + 1] = { "DOWN_START", env.viewState.down }
    end

    function MoveViewDownStop()
        env.viewState.down = nil
        env.viewEvents[#env.viewEvents + 1] = { "DOWN_STOP" }
    end

    function FlipCameraYaw(angle)
        env.cameraFlips[#env.cameraFlips + 1] = angle
    end

    function GetCursorPosition()
        return env.cursorX, env.cursorY
    end

    function GetCursorInfo()
        return env.cursorInfo
    end

    function SpellIsTargeting()
        return env.spellTargeting
    end

    function GetCurrentKeyBoardFocus()
        return env.keyboardFocus
    end

    function GetMouseFoci()
        return env.mouseFoci
    end

    GetMouseFocus = nil

    function IsMouseButtonDown()
        return env.mouseButtonDown
    end

    function GetCVar(name)
        return env.cvars[name]
    end

    function GetCVarBool(name)
        return env.cvars[name] and true or false
    end

    function IsLeftShiftKeyDown() return env.modifiers.LSHIFT end
    function IsRightShiftKeyDown() return env.modifiers.RSHIFT end
    function IsShiftKeyDown() return env.modifiers.LSHIFT or env.modifiers.RSHIFT end

    function IsLeftAltKeyDown() return env.modifiers.LALT end
    function IsRightAltKeyDown() return env.modifiers.RALT end
    function IsAltKeyDown() return env.modifiers.LALT or env.modifiers.RALT end

    function IsLeftControlKeyDown() return env.modifiers.LCTRL end
    function IsRightControlKeyDown() return env.modifiers.RCTRL end
    function IsControlKeyDown() return env.modifiers.LCTRL or env.modifiers.RCTRL end

    function GetBindingKey(command)
        local pair = env.bindings[command]
        if not pair then
            return nil, nil
        end
        return pair[1], pair[2]
    end

    function GetBindingAction(key)
        return env.bindingActions[key] or ""
    end

    function InCombatLockdown()
        return env.inCombat
    end

    function ClearOverrideBindings(owner)
        if env.inCombat then
            error("ClearOverrideBindings called during combat lockdown!")
        end
        env.overrides[owner] = {}
        env.fireEvent("UPDATE_BINDINGS")
    end

    function SetOverrideBinding(owner, _, key, command)
        if env.inCombat then
            error("SetOverrideBinding called during combat lockdown!")
        end
        env.overrides[owner] = env.overrides[owner] or {}
        env.overrides[owner][key] = command
        env.fireEvent("UPDATE_BINDINGS")
    end

    function GetUIPanel(slot)
        return env.uiPanels[slot]
    end

    MinimalSliderWithSteppersMixin = {
        Label = {
            Right = "RIGHT",
            Min = "MIN",
            Max = "MAX",
            Top = "TOP",
        },
    }

    Settings = {
        VarType = {
            Boolean = "boolean",
            String = "string",
            Number = "number",
        },
        RegisterVerticalLayoutCategory = function(name)
            local id = #env.settings.categories + 1
            local cat = { ID = id, name = name }
            function cat:GetID()
                return self.ID
            end
            local layout = {}
            layout.AddInitializer = function(_, initializer)
                env.settings.buttons[#env.settings.buttons + 1] = initializer
            end
            env.settings.categories[id] = cat
            return cat, layout
        end,
        RegisterAddOnCategory = function(category)
            env.settings.registeredCategories[#env.settings.registeredCategories + 1] = category
        end,
        RegisterProxySetting = function(category, variable, varType, name, defaultValue, getter, setter)
            local s = {
                category = category,
                variable = variable,
                varType = varType,
                name = name,
                defaultValue = defaultValue,
                get = getter,
                set = setter,
            }
            env.settings.byVar[variable] = s
            return s
        end,
        CreateControlTextContainer = function()
            local data = {}
            local container = {}
            container.Add = function(_, value, label)
                data[#data + 1] = { value = value, label = label }
            end
            container.GetData = function()
                return data
            end
            return container
        end,
        CreateCheckbox = function(category, setting, tooltip)
            env.settings.controls[#env.settings.controls + 1] = {
                kind = "checkbox",
                category = category,
                setting = setting,
                tooltip = tooltip,
            }
        end,
        CreateDropdown = function(category, setting, optionsFn, tooltip)
            env.settings.controls[#env.settings.controls + 1] = {
                kind = "dropdown",
                category = category,
                setting = setting,
                optionsFn = optionsFn,
                tooltip = tooltip,
            }
        end,
        CreateSliderOptions = function(minVal, maxVal, step)
            local optsObj = { min = minVal, max = maxVal, step = step, formatters = {} }
            function optsObj:SetLabelFormatter(labelKey, fn)
                self.formatters[labelKey] = fn
            end
            return optsObj
        end,
        CreateSlider = function(category, setting, sliderOptions, tooltip)
            env.settings.controls[#env.settings.controls + 1] = {
                kind = "slider",
                category = category,
                setting = setting,
                sliderOptions = sliderOptions,
                tooltip = tooltip,
            }
        end,
        OpenToCategory = function(categoryID)
            env.settings.openedCategoryID = categoryID
        end,
        NotifyUpdate = function(variable)
            env.settings.notified[#env.settings.notified + 1] = variable
        end,
    }

    function CreateSettingsButtonInitializer(label, buttonText, onClick, tooltip, addSearchTags)
        return {
            label = label,
            buttonText = buttonText,
            onClick = onClick,
            tooltip = tooltip,
            addSearchTags = addSearchTags,
        }
    end

    -- Helper methods for tests
    function env.makeMockFrame(name, parent, frameOpts)
        return makeFrame(name, parent, frameOpts)
    end

    function env.fireEvent(event, ...)
        for i = 1, #env.allFrames do
            local f = env.allFrames[i]
            if f._events[event] and f._scripts.OnEvent then
                f._scripts.OnEvent(f, event, ...)
            end
        end
    end

    function env.tick(elapsed)
        env.now = env.now + (elapsed or 0)
        for i = 1, #env.allFrames do
            local f = env.allFrames[i]
            if f._scripts.OnUpdate then
                f._scripts.OnUpdate(f, elapsed)
            end
        end
    end

    function env.pressModifier(key)
        env.modifiers[key] = true
        env.fireEvent("MODIFIER_STATE_CHANGED", key, 1)
    end

    function env.releaseModifier(key)
        env.modifiers[key] = false
        env.fireEvent("MODIFIER_STATE_CHANGED", key, 0)
    end

    function env.dragCursor(dx, dy, elapsed)
        env.cursorX = env.cursorX + (dx or 0)
        env.cursorY = env.cursorY + (dy or 0)
        env.tick(elapsed or 0.016)
    end

    function env.slash(cmd)
        SlashCmdList["TRACKPADSTEER"](cmd)
    end

    function env.getOverrides()
        local owner = env.frames["TrackpadSteerBindingFrame"]
        return (owner and env.overrides[owner]) or {}
    end

    function env.loadAddon()
        local chunk, err = loadfile("TrackpadSteer/TrackpadSteer.lua")
        assert(chunk, "Failed to load TrackpadSteer.lua: " .. tostring(err))
        chunk("TrackpadSteer")
        env.fireEvent("ADDON_LOADED", "TrackpadSteer")
        env.fireEvent("PLAYER_LOGIN")
    end

    return env
end

return MockWoW
