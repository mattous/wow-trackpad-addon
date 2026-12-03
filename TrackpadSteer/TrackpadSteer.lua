-- TrackpadSteer: Smooth trackpad character steering for WoW Forever

local ADDON_NAME = ...

-- Keybinding display strings (shown in Options -> Keybindings -> AddOns)
BINDING_HEADER_TRACKPADSTEER = "TrackpadSteer"
BINDING_NAME_TRACKPADSTEER_HOLD = "Hold to Steer"
BINDING_NAME_TRACKPADSTEER_TOGGLE = "Toggle Steering"
BINDING_NAME_TRACKPADSTEER_CAMERA_HOLD = "Hold to Move Camera"
BINDING_NAME_TRACKPADSTEER_FLIP_CAMERA = "Flip Camera 180°"

-- Default saved configuration
local DEFAULTS = {
    enabled = true,
    holdKey = "SHIFT",     -- SHIFT, LSHIFT, RSHIFT, ALT, LALT, RALT, CTRL, LCTRL, RCTRL, NONE
    cameraKey = "CTRL",    -- Modifier key for orbiting the camera without turning your character
    flipKey = "ALT",       -- Modifier key to instantly flip the camera 180 degrees
    flipMode = "TAP",      -- TAP (quick-tap toggle) or HOLD (hold to look behind, flips back on release)
    steerDragThreshold = 6, -- Cursor movement (UI px) before modifier steering engages (0 = instant; >0 preserves Shift+Right-Click looting)
    camSpeed = 1.0,        -- Sensitivity multiplier for camera orbit (0.2 - 5.0)
    camInvertX = false,    -- Invert horizontal (left/right) camera orbit
    camInvertY = false,    -- Invert vertical (up/down) camera orbit
    allowJump = true,      -- Allow jumping while holding steer/camera modifiers
    guardModifierTraps = false, -- Optionally block default WoW shortcuts (Ctrl+S, Ctrl+M, Ctrl+R, Shift+M, Alt+Z) while holding modifiers
    ignoreOverUI = true,   -- Don't start modifier steer/orbit when cursor is over UI (allows Shift/Ctrl-clicking chat, bags, etc.)
    autoPause = true,      -- Auto-pause toggle steering when menus, bags, map, or chat are open
    showIndicator = true,  -- Show subtle on-screen pill while Toggle Mode is active
    showReticle = false,   -- Show subtle center dot while steering is active
    showStartupMessage = true, -- Print a chat status line when the addon loads
}

-- Supported modifier keys and their live state-check functions
local MODIFIER_CONFIG = {
    SHIFT = {
        label = "Shift (Left or Right)",
        bindingPrefix = "SHIFT",
        matches = { LSHIFT = true, RSHIFT = true },
        isDown = function() return IsShiftKeyDown and IsShiftKeyDown() end,
    },
    LSHIFT = {
        label = "Left Shift",
        bindingPrefix = "SHIFT",
        matches = { LSHIFT = true },
        isDown = function() return IsLeftShiftKeyDown and IsLeftShiftKeyDown() end,
    },
    RSHIFT = {
        label = "Right Shift",
        bindingPrefix = "SHIFT",
        matches = { RSHIFT = true },
        isDown = function() return IsRightShiftKeyDown and IsRightShiftKeyDown() end,
    },
    ALT = {
        label = "Option / Alt (Left or Right)",
        bindingPrefix = "ALT",
        matches = { LALT = true, RALT = true },
        isDown = function() return IsAltKeyDown and IsAltKeyDown() end,
    },
    LALT = {
        label = "Left Option / Alt",
        bindingPrefix = "ALT",
        matches = { LALT = true },
        isDown = function() return IsLeftAltKeyDown and IsLeftAltKeyDown() end,
    },
    RALT = {
        label = "Right Option / Alt",
        bindingPrefix = "ALT",
        matches = { RALT = true },
        isDown = function() return IsRightAltKeyDown and IsRightAltKeyDown() end,
    },
    CTRL = {
        label = "Control (Left or Right)",
        bindingPrefix = "CTRL",
        matches = { LCTRL = true, RCTRL = true },
        isDown = function() return IsControlKeyDown and IsControlKeyDown() end,
    },
    LCTRL = {
        label = "Left Control",
        bindingPrefix = "CTRL",
        matches = { LCTRL = true },
        isDown = function() return IsLeftControlKeyDown and IsLeftControlKeyDown() end,
    },
    RCTRL = {
        label = "Right Control",
        bindingPrefix = "CTRL",
        matches = { RCTRL = true },
        isDown = function() return IsRightControlKeyDown and IsRightControlKeyDown() end,
    },
    NONE = {
        label = "None (use Keybindings menu)",
        bindingPrefix = nil,
        matches = {},
        isDown = function() return false end,
    },
}

local MODIFIER_ORDER = {
    "SHIFT", "LSHIFT", "RSHIFT",
    "ALT", "LALT", "RALT",
    "CTRL", "LCTRL", "RCTRL",
    "NONE",
}

local SETTING_VARS = {
    enabled = "TRACKPADSTEER_ENABLED",
    holdKey = "TRACKPADSTEER_HOLD_KEY",
    cameraKey = "TRACKPADSTEER_CAMERA_KEY",
    flipKey = "TRACKPADSTEER_FLIP_KEY",
    flipMode = "TRACKPADSTEER_FLIP_MODE",
    steerDragThreshold = "TRACKPADSTEER_DRAG_THRESHOLD",
    camSpeed = "TRACKPADSTEER_CAM_SPEED",
    camInvertX = "TRACKPADSTEER_CAM_INVERT_X",
    camInvertY = "TRACKPADSTEER_CAM_INVERT_Y",
    allowJump = "TRACKPADSTEER_ALLOW_JUMP",
    guardModifierTraps = "TRACKPADSTEER_GUARD_TRAPS",
    ignoreOverUI = "TRACKPADSTEER_IGNORE_OVER_UI",
    autoPause = "TRACKPADSTEER_AUTO_PAUSE",
    showIndicator = "TRACKPADSTEER_SHOW_INDICATOR",
    showReticle = "TRACKPADSTEER_SHOW_RETICLE",
    showStartupMessage = "TRACKPADSTEER_STARTUP_MSG",
}

-- Default Blizzard modifier shortcuts that commonly misfire while holding steering/camera modifiers.
-- Each guard only applies when its prefix is an active hold modifier AND the combo is still on Blizzard's default.
local MODIFIER_TRAP_GUARDS = {
    { prefix = "CTRL",  key = "S", defaultTrap = "TOGGLESOUND",              fallbackAction = "MOVEBACKWARD" },
    { prefix = "CTRL",  key = "M", defaultTrap = "TOGGLEMUSIC",              fallbackAction = "TOGGLEWORLDMAP" },
    { prefix = "CTRL",  key = "R", defaultTrap = "TOGGLEFPS",                fallbackAction = "REPLY" },
    { prefix = "SHIFT", key = "M", defaultTrap = "TOGGLEBATTLEFIELDMINIMAP", fallbackAction = "TOGGLEWORLDMAP" },
    { prefix = "ALT",   key = "Z", defaultTrap = "TOGGLEUI",                 fallbackAction = "TOGGLESHEATH" },
}

-- Runtime state
local db = nil
local settingsCategory = nil
local heldModifiers = {}       -- Map of modifier key string -> true while held
local holdModifierActive = false
local holdModifierEngaged = false
local holdStartX, holdStartY = nil, nil
local holdBindingActive = false
local cameraModifierActive = false
local cameraBindingActive = false
local flipTapPending = false
local flipTapCancelled = false
local flipPressTime = 0
local flipHoldFlipped = false
local flipBindingFlipped = false
local toggleActive = false
local togglePaused = false
local addonStartedMouselook = false
local elapsedSinceCheck = 0
local pendingBindingUpdate = false
local appliedOverrideSignature = nil

-- Camera orbit tracking state
local lastCursorX, lastCursorY = nil, nil
local activeYawDir = 0         -- -1 left, 0 stopped, 1 right
local activePitchDir = 0       -- -1 down, 0 stopped, 1 up

local UPDATE_INTERVAL = 0.05   -- 20 Hz safety check when steering/toggled
local FLIP_TAP_MAX_DURATION = 0.35 -- Max hold duration (seconds) for Alt tap-to-flip
local BASE_DEGREES_PER_UI_UNIT = 0.35
local MAX_VIEW_SPEED = 12.0

-- Chat helper
local function Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff4fd1c5TrackpadSteer:|r " .. tostring(msg))
    end
end

-- Check if any blocking input is active (typing in chat/edit box, dragging an item/spell, or aiming a ground-targeted spell)
local function IsInputBlocked()
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() ~= nil then
        return true
    end
    if GetCursorInfo and GetCursorInfo() ~= nil then
        return true
    end
    if SpellIsTargeting and SpellIsTargeting() then
        return true
    end
    return false
end

-- Check if UI menus/panels/bags are open so Toggle Mode can temporarily release the cursor
local function ShouldSuspendToggle()
    if IsInputBlocked() then
        return true
    end

    if GameMenuFrame and GameMenuFrame:IsShown() then return true end
    if SettingsPanel and SettingsPanel:IsShown() then return true end
    if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then return true end
    if KeyBindingFrame and KeyBindingFrame:IsShown() then return true end
    if WorldMapFrame and WorldMapFrame:IsShown() then return true end
    if LootFrame and LootFrame:IsShown() then return true end
    if CinematicFrame and CinematicFrame:IsShown() then return true end
    if MovieFrame and MovieFrame:IsShown() then return true end

    if GetUIPanel then
        if GetUIPanel("left")
            or GetUIPanel("center")
            or GetUIPanel("right")
            or GetUIPanel("doublewide")
            or GetUIPanel("fullscreen")
        then
            return true
        end
    end

    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
        return true
    end

    local numBags = NUM_CONTAINER_FRAMES or 13
    for i = 1, numBags do
        local bag = _G["ContainerFrame" .. i]
        if bag and bag:IsShown() then
            return true
        end
    end

    local numPopups = STATICPOPUP_NUMDIALOGS or 4
    for i = 1, numPopups do
        local popup = _G["StaticPopup" .. i]
        if popup and popup:IsShown() then
            return true
        end
    end

    return false
end

-- Subtle status indicator (shown only when Toggle Mode is active)
local indicator = CreateFrame("Frame", "TrackpadSteerIndicator", UIParent)
indicator:SetSize(118, 22)
indicator:SetPoint("TOP", UIParent, "TOP", 0, -48)
indicator:SetFrameStrata("HIGH")
indicator:Hide()

local indicatorBg = indicator:CreateTexture(nil, "BACKGROUND")
indicatorBg:SetAllPoints(true)
indicatorBg:SetColorTexture(0.06, 0.08, 0.10, 0.72)

local indicatorText = indicator:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
indicatorText:SetPoint("CENTER", indicator, "CENTER", 0, 0)

local function UpdateIndicator()
    if not db or not db.showIndicator or not toggleActive then
        indicator:Hide()
        return
    end

    if togglePaused then
        indicatorText:SetText("|cffffc857STEER: PAUSED|r")
    else
        indicatorText:SetText("|cff4fd1c5STEER: ON|r")
    end
    indicator:Show()
end

-- Optional subtle center dot shown while steering is active (0% idle CPU)
local reticle = CreateFrame("Frame", "TrackpadSteerReticle", UIParent)
reticle:SetSize(6, 6)
reticle:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
reticle:SetFrameStrata("HIGH")
reticle:Hide()

local reticleBorder = reticle:CreateTexture(nil, "BACKGROUND")
reticleBorder:SetAllPoints(true)
reticleBorder:SetColorTexture(0.0, 0.0, 0.0, 0.78)

local reticleCore = reticle:CreateTexture(nil, "ARTWORK")
reticleCore:SetSize(4, 4)
reticleCore:SetPoint("CENTER", reticle, "CENTER", 0, 0)
reticleCore:SetColorTexture(0.31, 0.82, 0.77, 0.92)

local function UpdateReticle()
    if db and db.showReticle and addonStartedMouselook and IsMouselooking() then
        reticle:Show()
    else
        reticle:Hide()
    end
end

-- Skip forbidden/nameplate frames so hovering a mob nameplate in the 3D world still steers
local function IsWorldOverlayFrame(f)
    local cur = f
    for _ = 1, 5 do
        if not cur then
            return false
        end
        if cur.IsForbidden and cur:IsForbidden() then
            return true
        end
        local name = cur.GetName and cur:GetName()
        if name and name:find("^NamePlate") then
            return true
        end
        cur = cur.GetParent and cur:GetParent()
    end
    return false
end

-- Check if the cursor is currently over an interactive UI frame (chat, bags, quest log, vendor, etc.)
local function IsCursorOverUI()
    if GetMouseFoci then
        local foci = GetMouseFoci()
        if foci then
            for i = 1, #foci do
                local f = foci[i]
                if f and f ~= WorldFrame and f ~= UIParent and f ~= indicator and f ~= reticle then
                    if not IsWorldOverlayFrame(f) then
                        return true
                    end
                end
            end
        end
        return false
    elseif GetMouseFocus then
        local f = GetMouseFocus()
        if f and f ~= WorldFrame and f ~= UIParent and f ~= indicator and f ~= reticle then
            if not IsWorldOverlayFrame(f) then
                return true
            end
        end
        return false
    end
    return false
end

-- Mouselook control wrappers
local function StartSteer()
    if not IsMouselooking() then
        MouselookStart()
        addonStartedMouselook = true
    end
    UpdateReticle()
end

local function StopSteer()
    if addonStartedMouselook then
        if IsMouselooking() then
            MouselookStop()
        end
        addonStartedMouselook = false
    end
    UpdateReticle()
end

-- Camera orbit wrappers (orbits camera around character without changing facing)
local function StopCameraOrbit()
    if activeYawDir == 1 then
        MoveViewRightStop()
    elseif activeYawDir == -1 then
        MoveViewLeftStop()
    end
    if activePitchDir == 1 then
        MoveViewUpStop()
    elseif activePitchDir == -1 then
        MoveViewDownStop()
    end
    activeYawDir = 0
    activePitchDir = 0
    lastCursorX = nil
    lastCursorY = nil
end

local function UpdateCameraOrbit(elapsed)
    -- Don't fight mouselook steering, text input, or mouse clicks (e.g. Ctrl+Right-Click looting)
    if IsMouselooking() or IsInputBlocked() or (IsMouseButtonDown and IsMouseButtonDown()) then
        StopCameraOrbit()
        return
    end

    local cx, cy = GetCursorPosition()
    if not lastCursorX or not lastCursorY then
        lastCursorX, lastCursorY = cx, cy
        return
    end

    local scale = (UIParent and UIParent:GetEffectiveScale()) or 1
    local dx = (cx - lastCursorX) / scale
    local dy = (cy - lastCursorY) / scale
    lastCursorX, lastCursorY = cx, cy

    local dt = math.max(elapsed or 0.016, 0.004)
    local degPerUnit = BASE_DEGREES_PER_UI_UNIT * (db and db.camSpeed or 1.0)

    -- Horizontal yaw (MoveViewLeft orbits camera counter-clockwise so view pans right, matching mouse drag)
    local hdx = (db and db.camInvertX) and -dx or dx

    if hdx > 0.05 then
        local yawMoveSpeed = tonumber(GetCVar and GetCVar("cameraYawMoveSpeed")) or 180
        local speed = math.min((hdx * degPerUnit) / (dt * yawMoveSpeed), MAX_VIEW_SPEED)
        if activeYawDir == 1 then
            MoveViewRightStop()
        end
        MoveViewLeftStart(speed)
        activeYawDir = -1
    elseif hdx < -0.05 then
        local yawMoveSpeed = tonumber(GetCVar and GetCVar("cameraYawMoveSpeed")) or 180
        local speed = math.min((-hdx * degPerUnit) / (dt * yawMoveSpeed), MAX_VIEW_SPEED)
        if activeYawDir == -1 then
            MoveViewLeftStop()
        end
        MoveViewRightStart(speed)
        activeYawDir = 1
    elseif activeYawDir ~= 0 then
        if activeYawDir == 1 then
            MoveViewRightStop()
        else
            MoveViewLeftStop()
        end
        activeYawDir = 0
    end

    -- Vertical pitch (respect WoW's mouseInvertPitch CVar plus optional /ts caminvert y)
    local invertPitch = (GetCVarBool and GetCVarBool("mouseInvertPitch")) or false
    if db and db.camInvertY then
        invertPitch = not invertPitch
    end
    local pdy = invertPitch and -dy or dy

    if pdy > 0.05 then
        local pitchMoveSpeed = tonumber(GetCVar and GetCVar("cameraPitchMoveSpeed")) or 90
        local speed = math.min((pdy * degPerUnit) / (dt * pitchMoveSpeed), MAX_VIEW_SPEED)
        if activePitchDir == -1 then
            MoveViewDownStop()
        end
        MoveViewUpStart(speed)
        activePitchDir = 1
    elseif pdy < -0.05 then
        local pitchMoveSpeed = tonumber(GetCVar and GetCVar("cameraPitchMoveSpeed")) or 90
        local speed = math.min((-pdy * degPerUnit) / (dt * pitchMoveSpeed), MAX_VIEW_SPEED)
        if activePitchDir == 1 then
            MoveViewUpStop()
        end
        MoveViewDownStart(speed)
        activePitchDir = -1
    elseif activePitchDir ~= 0 then
        if activePitchDir == 1 then
            MoveViewUpStop()
        else
            MoveViewDownStop()
        end
        activePitchDir = 0
    end
end

-- Event & update frame
local frame = CreateFrame("Frame", "TrackpadSteerFrame")

local function RefreshUpdateScript()
    if holdModifierActive or toggleActive or cameraModifierActive or cameraBindingActive or flipTapPending or flipHoldFlipped then
        frame:SetScript("OnUpdate", frame.OnUpdateHandler)
    else
        frame:SetScript("OnUpdate", nil)
        elapsedSinceCheck = 0
    end
end

-- Reconcile desired steering + camera orbit states
local function SyncSteering()
    if not db or not db.enabled then
        toggleActive = false
        togglePaused = false
        holdModifierActive = false
        holdModifierEngaged = false
        holdStartX, holdStartY = nil, nil
        holdBindingActive = false
        cameraModifierActive = false
        cameraBindingActive = false
        flipTapPending = false
        flipTapCancelled = false
        if flipHoldFlipped or flipBindingFlipped then
            flipHoldFlipped = false
            flipBindingFlipped = false
            if FlipCameraYaw then
                FlipCameraYaw(180)
            end
        end
        StopSteer()
        StopCameraOrbit()
        UpdateIndicator()
        UpdateReticle()
        RefreshUpdateScript()
        return
    end

    local holdActive = (holdModifierActive and holdModifierEngaged) or holdBindingActive
    local cameraActive = cameraModifierActive or cameraBindingActive
    local effectiveToggle = false

    if toggleActive then
        if db.autoPause and ShouldSuspendToggle() then
            togglePaused = true
            effectiveToggle = false
        else
            togglePaused = false
            effectiveToggle = true
        end
    else
        togglePaused = false
    end

    local shouldSteer = holdActive or effectiveToggle

    if shouldSteer then
        StopCameraOrbit()
        if not IsInputBlocked() then
            StartSteer()
        end
    else
        StopSteer()
        if cameraActive and not IsInputBlocked() then
            if not lastCursorX then
                lastCursorX, lastCursorY = GetCursorPosition()
            end
        else
            StopCameraOrbit()
        end
    end

    UpdateIndicator()
    UpdateReticle()
    RefreshUpdateScript()
end

local function CheckModifierHeld(keyName)
    local cfg = keyName and MODIFIER_CONFIG[keyName]
    if not cfg then
        return false
    end
    for modKey in pairs(cfg.matches) do
        if heldModifiers[modKey] then
            return true
        end
    end
    return false
end

-- Frame update handler (only attached while steering, toggled, orbiting camera, or tracking a flip tap)
function frame.OnUpdateHandler(_, elapsed)
    -- Cancel pending flip-camera tap if the player clicks (e.g. Alt+Right-Click looting) or holds past tap window
    if flipTapPending then
        local now = GetTime and GetTime() or 0
        if (IsMouseButtonDown and IsMouseButtonDown()) or (now - flipPressTime > FLIP_TAP_MAX_DURATION) then
            flipTapPending = false
            flipTapCancelled = true
            RefreshUpdateScript()
        end
    end

    -- Engage modifier steering once cursor moves past the drag threshold (preserves Shift+Right-Click looting)
    if holdModifierActive and not holdModifierEngaged and db and db.enabled then
        if IsMouseButtonDown and IsMouseButtonDown() then
            holdStartX, holdStartY = GetCursorPosition()
        elseif not IsInputBlocked() then
            local cx, cy = GetCursorPosition()
            if not holdStartX or not holdStartY then
                holdStartX, holdStartY = cx, cy
            else
                local scale = (UIParent and UIParent:GetEffectiveScale()) or 1
                local dx = (cx - holdStartX) / scale
                local dy = (cy - holdStartY) / scale
                local threshold = db.steerDragThreshold or 0
                if (dx * dx + dy * dy) >= (threshold * threshold) then
                    holdModifierEngaged = true
                    SyncSteering()
                end
            end
        end
    end

    -- Drive camera orbit smoothly every frame while camera key is held
    if cameraModifierActive or cameraBindingActive then
        UpdateCameraOrbit(elapsed)
    end

    elapsedSinceCheck = elapsedSinceCheck + elapsed
    if elapsedSinceCheck < UPDATE_INTERVAL then
        return
    end
    elapsedSinceCheck = 0

    -- Recover cleanly if the OS swallowed a modifier key-up (e.g., Cmd+Tab)
    local modifierChanged = false
    if holdModifierActive and db then
        local cfg = MODIFIER_CONFIG[db.holdKey]
        if cfg and cfg.isDown and not cfg.isDown() then
            holdModifierActive = false
            holdModifierEngaged = false
            holdStartX, holdStartY = nil, nil
            modifierChanged = true
        end
    end
    if cameraModifierActive and db then
        local cfg = MODIFIER_CONFIG[db.cameraKey]
        if cfg and cfg.isDown and not cfg.isDown() then
            cameraModifierActive = false
            modifierChanged = true
        end
    end
    if flipHoldFlipped and db then
        local cfg = MODIFIER_CONFIG[db.flipKey]
        if cfg and cfg.isDown and not cfg.isDown() then
            flipHoldFlipped = false
            if FlipCameraYaw then
                FlipCameraYaw(180)
            end
            modifierChanged = true
        end
    end
    if modifierChanged then
        wipe(heldModifiers)
        SyncSteering()
        return
    end

    -- Keep toggle mode synced with UI panels / chat / bags
    if toggleActive then
        local shouldPause = db and db.autoPause and ShouldSuspendToggle()
        if shouldPause ~= togglePaused then
            SyncSteering()
        elseif not shouldPause and not IsMouselooking() and not IsInputBlocked() then
            -- Re-engage steering if mouselook dropped while toggle is active
            StartSteer()
        end
    end
end

-- Global functions called by Bindings.xml and macros
function TrackpadSteer_OnHoldBinding(keystate)
    if not db or not db.enabled then
        return
    end
    if keystate == "down" then
        if IsInputBlocked() then
            return
        end
        holdBindingActive = true
    else
        holdBindingActive = false
    end
    SyncSteering()
end

function TrackpadSteer_OnCameraBinding(keystate)
    if not db or not db.enabled then
        return
    end
    if keystate == "down" then
        if IsInputBlocked() then
            return
        end
        cameraBindingActive = true
    else
        cameraBindingActive = false
    end
    SyncSteering()
end

function TrackpadSteer_Toggle()
    if not db or not db.enabled then
        Print("Addon is currently disabled. Use |cffffff00/ts enable|r to re-enable.")
        return
    end
    toggleActive = not toggleActive
    SyncSteering()
    if toggleActive then
        Print("Toggle steering |cff4fd1c5ON|r.")
    else
        Print("Toggle steering |cffff6b6bOFF|r.")
    end
end

function TrackpadSteer_FlipCamera()
    if not db or not db.enabled then
        return
    end
    if IsInputBlocked() then
        return
    end
    if FlipCameraYaw then
        FlipCameraYaw(180)
    end
end

function TrackpadSteer_OnFlipBinding(keystate)
    if not db or not db.enabled then
        return
    end
    if db.flipMode == "HOLD" then
        if keystate == "down" then
            if IsInputBlocked() or flipBindingFlipped then
                return
            end
            flipBindingFlipped = true
            if FlipCameraYaw then
                FlipCameraYaw(180)
            end
        else
            if flipBindingFlipped then
                flipBindingFlipped = false
                if FlipCameraYaw then
                    FlipCameraYaw(180)
                end
            end
        end
    elseif keystate == "down" then
        TrackpadSteer_FlipCamera()
    end
end

-- Override binding frame (session-only, never overwrites saved WoW keybindings)
local overrideFrame = CreateFrame("Frame", "TrackpadSteerBindingFrame")

-- Ensure pressing Jump (e.g. Space) and Move Backward (e.g. Ctrl+S) still work while
-- holding the steering or camera modifier instead of triggering default WoW UI toggles.
local function UpdateMovementOverrides()
    if InCombatLockdown and InCombatLockdown() then
        pendingBindingUpdate = true
        return
    end

    pendingBindingUpdate = false

    local desired = {}
    if db and db.enabled then
        local prefixes = {}
        local holdCfg = MODIFIER_CONFIG[db.holdKey]
        if holdCfg and holdCfg.bindingPrefix then
            prefixes[holdCfg.bindingPrefix] = true
        end
        local camCfg = MODIFIER_CONFIG[db.cameraKey]
        if camCfg and camCfg.bindingPrefix then
            prefixes[camCfg.bindingPrefix] = true
        end

        if db.allowJump then
            local j1, j2 = GetBindingKey("JUMP")
            for prefix in pairs(prefixes) do
                if j1 and not j1:find("-", 1, true) then
                    desired[prefix .. "-" .. j1] = "JUMP"
                end
                if j2 and not j2:find("-", 1, true) then
                    desired[prefix .. "-" .. j2] = "JUMP"
                end
            end
        end

        -- Guard default Blizzard modifier traps (Ctrl+S mute, Ctrl+M music, Ctrl+R FPS, Shift+M zone map, Alt+Z hide UI)
        if db.guardModifierTraps then
            for i = 1, #MODIFIER_TRAP_GUARDS do
                local guard = MODIFIER_TRAP_GUARDS[i]
                if prefixes[guard.prefix] then
                    local combo = guard.prefix .. "-" .. guard.key
                    if GetBindingAction(combo) == guard.defaultTrap then
                        local baseAction = GetBindingAction(guard.key)
                        if not baseAction or baseAction == "" then
                            baseAction = guard.fallbackAction
                        end
                        if baseAction and baseAction ~= "" then
                            desired[combo] = baseAction
                        end
                    end
                end
            end
        end
    end

    local keys = {}
    for k in pairs(desired) do
        keys[#keys + 1] = k
    end
    table.sort(keys)

    local parts = {}
    for i = 1, #keys do
        local k = keys[i]
        parts[i] = k .. "=" .. desired[k]
    end
    local signature = table.concat(parts, ";")
    if signature == appliedOverrideSignature then
        return
    end

    appliedOverrideSignature = signature
    ClearOverrideBindings(overrideFrame)
    for i = 1, #keys do
        local k = keys[i]
        SetOverrideBinding(overrideFrame, true, k, desired[k])
    end
end

-- Native Blizzard Settings UI (Options -> AddOns -> TrackpadSteer)
-- Uses Blizzard's virtualized vertical layout so widgets are only created when the menu is opened (0% idle CPU).
local function NotifySettingChanged(dbKey)
    if Settings and Settings.NotifyUpdate and SETTING_VARS[dbKey] then
        Settings.NotifyUpdate(SETTING_VARS[dbKey])
    end
end

local function ResetDefaults()
    if not db then
        return
    end
    wipe(heldModifiers)
    holdModifierActive = false
    holdModifierEngaged = false
    holdStartX, holdStartY = nil, nil
    holdBindingActive = false
    cameraModifierActive = false
    cameraBindingActive = false
    flipTapPending = false
    flipTapCancelled = false
    if flipHoldFlipped or flipBindingFlipped then
        flipHoldFlipped = false
        flipBindingFlipped = false
        if FlipCameraYaw then
            FlipCameraYaw(180)
        end
    end
    toggleActive = false
    togglePaused = false

    for k, v in pairs(DEFAULTS) do
        db[k] = v
    end

    SyncSteering()
    UpdateMovementOverrides()
    UpdateIndicator()
    UpdateReticle()

    for dbKey in pairs(SETTING_VARS) do
        NotifySettingChanged(dbKey)
    end

    Print("All settings reset to defaults.")
end

local function InitSettingsPanel()
    if settingsCategory or not Settings or not Settings.RegisterVerticalLayoutCategory then
        return
    end

    local createCheckbox = Settings.CreateCheckbox or Settings.CreateCheckBox
    local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown
    local createTextContainer = Settings.CreateControlTextContainer or Settings.CreateDropDownTextContainer
    if not createCheckbox or not createDropdown or not createTextContainer or not Settings.CreateSlider then
        return
    end

    local varTypeBool = (Settings.VarType and Settings.VarType.Boolean) or "boolean"
    local varTypeString = (Settings.VarType and Settings.VarType.String) or "string"
    local varTypeNumber = (Settings.VarType and Settings.VarType.Number) or "number"

    local category, layout = Settings.RegisterVerticalLayoutCategory("TrackpadSteer")
    settingsCategory = category

    local function addCheckbox(dbKey, label, tooltip, onChange)
        local setting = Settings.RegisterProxySetting(
            category,
            SETTING_VARS[dbKey],
            varTypeBool,
            label,
            DEFAULTS[dbKey],
            function()
                return db and db[dbKey]
            end,
            function(value)
                if not db then
                    return
                end
                db[dbKey] = value and true or false
                if onChange then
                    onChange(db[dbKey])
                end
            end
        )
        createCheckbox(category, setting, tooltip)
    end

    local function getModifierOptions()
        local container = createTextContainer()
        for i = 1, #MODIFIER_ORDER do
            local modKey = MODIFIER_ORDER[i]
            container:Add(modKey, MODIFIER_CONFIG[modKey].label)
        end
        return container:GetData()
    end

    local function addModifierDropdown(dbKey, label, tooltip, onChange)
        local setting = Settings.RegisterProxySetting(
            category,
            SETTING_VARS[dbKey],
            varTypeString,
            label,
            DEFAULTS[dbKey],
            function()
                return db and db[dbKey] or DEFAULTS[dbKey]
            end,
            function(value)
                if not db or not MODIFIER_CONFIG[value] then
                    return
                end
                db[dbKey] = value
                if onChange then
                    onChange(value)
                end
            end
        )
        createDropdown(category, setting, getModifierOptions, tooltip)
    end

    addCheckbox(
        "enabled",
        "Enable TrackpadSteer",
        "Master switch for TrackpadSteer steering, camera orbit, and movement overrides.",
        function()
            SyncSteering()
            UpdateMovementOverrides()
        end
    )

    addModifierDropdown(
        "holdKey",
        "Steer Hold Modifier",
        "Hold this modifier key and glide on the trackpad to steer your character and camera.",
        function()
            wipe(heldModifiers)
            holdModifierActive = false
            holdModifierEngaged = false
            holdStartX, holdStartY = nil, nil
            SyncSteering()
            UpdateMovementOverrides()
        end
    )

    local thresholdSetting = Settings.RegisterProxySetting(
        category,
        SETTING_VARS.steerDragThreshold,
        varTypeNumber,
        "Steer Drag Threshold",
        DEFAULTS.steerDragThreshold,
        function()
            return db and db.steerDragThreshold or DEFAULTS.steerDragThreshold
        end,
        function(value)
            if not db or type(value) ~= "number" then
                return
            end
            local clamped = math.max(0, math.min(20, value))
            db.steerDragThreshold = math.floor(clamped + 0.5)
        end
    )
    local thresholdOptions = Settings.CreateSliderOptions(0, 20, 1)
    if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label and thresholdOptions and thresholdOptions.SetLabelFormatter then
        thresholdOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            local px = math.floor(value + 0.5)
            if px <= 0 then
                return "0 px (Instant)"
            end
            return px .. " px"
        end)
    end
    Settings.CreateSlider(
        category,
        thresholdSetting,
        thresholdOptions,
        "How far you must move the cursor (in UI pixels) while holding the steer modifier before mouselook engages. Keeps Shift+Right-Click corpse looting and Shift+keybinds working. Set to 0 for instant engagement."
    )

    addModifierDropdown(
        "cameraKey",
        "Camera Orbit Hold Modifier",
        "Hold this modifier key and glide on the trackpad to orbit the camera without turning your character.",
        function()
            wipe(heldModifiers)
            cameraModifierActive = false
            SyncSteering()
            UpdateMovementOverrides()
        end
    )

    addModifierDropdown(
        "flipKey",
        "Flip Camera 180° Modifier",
        "Modifier key for Flip Camera 180°. Behavior depends on Flip Camera 180° Mode below (Tap to Flip or Hold to Look Behind).",
        function()
            wipe(heldModifiers)
            flipTapPending = false
            flipTapCancelled = false
            if flipHoldFlipped then
                flipHoldFlipped = false
                if FlipCameraYaw then
                    FlipCameraYaw(180)
                end
            end
            RefreshUpdateScript()
        end
    )

    local flipModeSetting = Settings.RegisterProxySetting(
        category,
        SETTING_VARS.flipMode,
        varTypeString,
        "Flip Camera 180° Mode",
        DEFAULTS.flipMode,
        function()
            return db and db.flipMode or DEFAULTS.flipMode
        end,
        function(value)
            if not db or (value ~= "TAP" and value ~= "HOLD") then
                return
            end
            db.flipMode = value
            flipTapPending = false
            flipTapCancelled = false
            if flipHoldFlipped then
                flipHoldFlipped = false
                if FlipCameraYaw then
                    FlipCameraYaw(180)
                end
            end
            RefreshUpdateScript()
        end
    )
    local function getFlipModeOptions()
        local container = createTextContainer()
        container:Add("TAP", "Tap to Flip (180° toggle)")
        container:Add("HOLD", "Hold to Look Behind (flips back on release)")
        return container:GetData()
    end
    createDropdown(
        category,
        flipModeSetting,
        getFlipModeOptions,
        "Tap to Flip: quick-tap and release flips 180° (cancels on clicks/long holds so Alt+Right-Click looting works). Hold to Look Behind: holding looks behind you and releasing snaps back forward."
    )

    local speedSetting = Settings.RegisterProxySetting(
        category,
        SETTING_VARS.camSpeed,
        varTypeNumber,
        "Camera Orbit Speed",
        DEFAULTS.camSpeed,
        function()
            return db and db.camSpeed or DEFAULTS.camSpeed
        end,
        function(value)
            if not db or type(value) ~= "number" then
                return
            end
            local clamped = math.max(0.2, math.min(5.0, value))
            db.camSpeed = math.floor(clamped * 100 + 0.5) / 100
        end
    )
    local sliderOptions = Settings.CreateSliderOptions(0.2, 5.0, 0.1)
    if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label and sliderOptions and sliderOptions.SetLabelFormatter then
        sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return string.format("%.1f", value)
        end)
    end
    Settings.CreateSlider(
        category,
        speedSetting,
        sliderOptions,
        "Sensitivity multiplier when orbiting the camera (0.2 to 5.0)."
    )

    addCheckbox(
        "camInvertX",
        "Invert Camera Left / Right",
        "Flip horizontal rotation direction when orbiting the camera."
    )

    addCheckbox(
        "camInvertY",
        "Invert Camera Up / Down",
        "Flip vertical pitch direction when orbiting the camera."
    )

    addCheckbox(
        "allowJump",
        "Allow Jump While Holding Modifiers",
        "Adds a session-only override so Jump (e.g. Shift+Space) still works instead of opening the PvP scoreboard.",
        function()
            UpdateMovementOverrides()
        end
    )

    addCheckbox(
        "guardModifierTraps",
        "Block Default Modifier Shortcuts",
        "When enabled, redirects default WoW shortcuts (Ctrl+S mute, Ctrl+M music, Ctrl+R FPS, Shift+M zone map, Alt+Z hide UI) to their base key action while holding active modifiers. Leave unchecked to keep WoW's original shortcuts working.",
        function()
            UpdateMovementOverrides()
        end
    )

    addCheckbox(
        "ignoreOverUI",
        "Preserve UI Shift/Ctrl-Clicks",
        "Skips starting modifier steering or camera orbit when hovering chat, bags, vendors, or other UI panels."
    )

    addCheckbox(
        "autoPause",
        "Auto-Pause Toggle Mode in Menus",
        "Automatically releases your cursor in Toggle Mode whenever menus, bags, maps, popups, or chat open.",
        function()
            SyncSteering()
        end
    )

    addCheckbox(
        "showIndicator",
        "Show Toggle Mode Indicator",
        "Displays a subtle on-screen STEER: ON / STEER: PAUSED pill while Toggle Mode is active.",
        function()
            UpdateIndicator()
        end
    )

    addCheckbox(
        "showReticle",
        "Show Center Dot While Steering",
        "Displays a small subtle dot at the center of the screen whenever your cursor is hidden during steering.",
        function()
            UpdateReticle()
        end
    )

    addCheckbox(
        "showStartupMessage",
        "Show Startup Chat Message",
        "Prints a brief TrackpadSteer status message in chat when logging in or reloading."
    )

    if CreateSettingsButtonInitializer and layout and layout.AddInitializer then
        local resetInitializer = CreateSettingsButtonInitializer(
            "Reset TrackpadSteer",
            "Reset to Defaults",
            ResetDefaults,
            "Restores all TrackpadSteer settings back to their default values.",
            true
        )
        layout:AddInitializer(resetInitializer)
    end

    Settings.RegisterAddOnCategory(category)
end

local function OpenSettingsPanel()
    if not settingsCategory or not Settings or not Settings.OpenToCategory then
        Print("Options panel is not available in this client. Use |cffffff00/ts help|r for slash commands.")
        return
    end
    local categoryID = (settingsCategory.GetID and settingsCategory:GetID()) or settingsCategory.ID
    Settings.OpenToCategory(categoryID)
end

-- Event handlers
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("UPDATE_BINDINGS")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("MODIFIER_STATE_CHANGED")
frame:RegisterEvent("PLAYER_LEAVING_WORLD")
frame:RegisterEvent("CINEMATIC_START")

frame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then
            return
        end

        if type(TrackpadSteerDB) ~= "table" then
            TrackpadSteerDB = {}
        end
        if TrackpadSteerDB.camInvert ~= nil and TrackpadSteerDB.camInvertY == nil then
            TrackpadSteerDB.camInvertY = TrackpadSteerDB.camInvert
        end
        TrackpadSteerDB.camInvert = nil
        for k, v in pairs(DEFAULTS) do
            if TrackpadSteerDB[k] == nil then
                TrackpadSteerDB[k] = v
            end
        end
        if not MODIFIER_CONFIG[TrackpadSteerDB.holdKey] then
            TrackpadSteerDB.holdKey = DEFAULTS.holdKey
        end
        if not MODIFIER_CONFIG[TrackpadSteerDB.cameraKey] then
            TrackpadSteerDB.cameraKey = DEFAULTS.cameraKey
        end
        if not MODIFIER_CONFIG[TrackpadSteerDB.flipKey] then
            TrackpadSteerDB.flipKey = DEFAULTS.flipKey
        end
        if TrackpadSteerDB.flipMode ~= "TAP" and TrackpadSteerDB.flipMode ~= "HOLD" then
            TrackpadSteerDB.flipMode = DEFAULTS.flipMode
        end
        if type(TrackpadSteerDB.camSpeed) ~= "number" or TrackpadSteerDB.camSpeed <= 0 then
            TrackpadSteerDB.camSpeed = DEFAULTS.camSpeed
        end
        if type(TrackpadSteerDB.steerDragThreshold) ~= "number"
            or TrackpadSteerDB.steerDragThreshold < 0
            or TrackpadSteerDB.steerDragThreshold > 20
        then
            TrackpadSteerDB.steerDragThreshold = DEFAULTS.steerDragThreshold
        end
        db = TrackpadSteerDB

        UpdateMovementOverrides()
        InitSettingsPanel()

        if db.showStartupMessage then
            local holdCfg = MODIFIER_CONFIG[db.holdKey]
            local camCfg = MODIFIER_CONFIG[db.cameraKey]
            Print("Loaded. Hold |cffffff00" .. holdCfg.label .. "|r to steer, |cffffff00" .. camCfg.label .. "|r to move camera. Type |cffffff00/ts|r or open |cffffff00Options -> AddOns -> TrackpadSteer|r.")
        end
        return
    end

    if event == "PLAYER_LOGIN" or event == "UPDATE_BINDINGS" then
        UpdateMovementOverrides()
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        if pendingBindingUpdate then
            UpdateMovementOverrides()
        end
        return
    end

    if event == "MODIFIER_STATE_CHANGED" then
        if not db or not db.enabled then
            return
        end
        local key, down = arg1, arg2
        if down == 1 then
            heldModifiers[key] = true
        else
            heldModifiers[key] = nil
        end

        local changed = false
        local uiBlockedOnDown = (down == 1) and (IsInputBlocked() or (db.ignoreOverUI and not IsMouselooking() and IsCursorOverUI()))

        local holdCfg = MODIFIER_CONFIG[db.holdKey]
        if holdCfg and holdCfg.matches[key] then
            if not uiBlockedOnDown then
                local wasHoldActive = holdModifierActive
                local nowHoldActive = CheckModifierHeld(db.holdKey)
                holdModifierActive = nowHoldActive
                if nowHoldActive and not wasHoldActive then
                    if (db.steerDragThreshold or 0) <= 0 then
                        holdModifierEngaged = true
                        holdStartX, holdStartY = nil, nil
                    else
                        holdModifierEngaged = false
                        holdStartX, holdStartY = GetCursorPosition()
                    end
                elseif not nowHoldActive then
                    holdModifierEngaged = false
                    holdStartX, holdStartY = nil, nil
                end
                changed = true
            end
        end

        local camCfg = MODIFIER_CONFIG[db.cameraKey]
        if camCfg and camCfg.matches[key] then
            if not uiBlockedOnDown then
                cameraModifierActive = CheckModifierHeld(db.cameraKey)
                changed = true
            end
        end

        local flipCfg = MODIFIER_CONFIG[db.flipKey]
        if flipCfg and flipCfg.matches[key] then
            if db.flipMode == "HOLD" then
                if down == 1 then
                    local otherHeld = false
                    for modKey in pairs(flipCfg.matches) do
                        if modKey ~= key and heldModifiers[modKey] then
                            otherHeld = true
                            break
                        end
                    end
                    if not otherHeld and not flipHoldFlipped and not uiBlockedOnDown and not (IsMouseButtonDown and IsMouseButtonDown()) then
                        flipHoldFlipped = true
                        TrackpadSteer_FlipCamera()
                        RefreshUpdateScript()
                    end
                else
                    if not CheckModifierHeld(db.flipKey) and flipHoldFlipped then
                        flipHoldFlipped = false
                        if FlipCameraYaw then
                            FlipCameraYaw(180)
                        end
                        RefreshUpdateScript()
                    end
                end
            else
                if down == 1 then
                    local otherHeld = false
                    for modKey in pairs(flipCfg.matches) do
                        if modKey ~= key and heldModifiers[modKey] then
                            otherHeld = true
                            break
                        end
                    end
                    if not otherHeld then
                        if uiBlockedOnDown or (IsMouseButtonDown and IsMouseButtonDown()) then
                            flipTapPending = false
                            flipTapCancelled = true
                        else
                            flipTapPending = true
                            flipTapCancelled = false
                            flipPressTime = GetTime and GetTime() or 0
                        end
                        RefreshUpdateScript()
                    end
                else
                    if not CheckModifierHeld(db.flipKey) then
                        local now = GetTime and GetTime() or 0
                        local shouldFlip = flipTapPending
                            and not flipTapCancelled
                            and not (IsMouseButtonDown and IsMouseButtonDown())
                            and (now - flipPressTime <= FLIP_TAP_MAX_DURATION)
                        flipTapPending = false
                        flipTapCancelled = false
                        RefreshUpdateScript()
                        if shouldFlip then
                            TrackpadSteer_FlipCamera()
                        end
                    end
                end
            end
        end

        if changed then
            SyncSteering()
        end
        return
    end

    if event == "PLAYER_LEAVING_WORLD" or event == "CINEMATIC_START" then
        wipe(heldModifiers)
        holdModifierActive = false
        holdModifierEngaged = false
        holdStartX, holdStartY = nil, nil
        holdBindingActive = false
        cameraModifierActive = false
        cameraBindingActive = false
        flipTapPending = false
        flipTapCancelled = false
        flipHoldFlipped = false
        flipBindingFlipped = false
        toggleActive = false
        togglePaused = false
        StopSteer()
        StopCameraOrbit()
        UpdateIndicator()
        RefreshUpdateScript()
    end
end)

-- Slash commands: /ts or /trackpadsteer
local function PrintStatus()
    local holdCfg = MODIFIER_CONFIG[db.holdKey]
    local camCfg = MODIFIER_CONFIG[db.cameraKey]
    local flipCfg = MODIFIER_CONFIG[db.flipKey]
    Print("Status: " .. (db.enabled and "|cff4fd1c5Enabled|r" or "|cffff6b6bDisabled|r"))
    Print("  Steer hold modifier: |cffffff00" .. db.holdKey .. "|r (" .. holdCfg.label .. ")")
    Print("  Steer drag threshold: |cffffff00" .. tostring(db.steerDragThreshold) .. " px|r" .. (db.steerDragThreshold == 0 and " (instant)" or ""))
    Print("  Camera hold modifier: |cffffff00" .. db.cameraKey .. "|r (" .. camCfg.label .. ")")
    Print("  Flip camera 180° modifier: |cffffff00" .. db.flipKey .. "|r (" .. flipCfg.label .. ", mode: " .. db.flipMode .. ")")
    Print(string.format(
        "  Camera speed: |cffffff00%.2f|r (invert X: %s, invert Y: %s)",
        db.camSpeed,
        db.camInvertX and "ON" or "OFF",
        db.camInvertY and "ON" or "OFF"
    ))
    Print("  Jump while holding: " .. (db.allowJump and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Block default modifier shortcuts: " .. (db.guardModifierTraps and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Preserve UI Shift/Ctrl-clicks: " .. (db.ignoreOverUI and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Toggle mode: " .. (toggleActive and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Auto-pause in menus/bags/chat: " .. (db.autoPause and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Toggle indicator: " .. (db.showIndicator and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Center dot while steering: " .. (db.showReticle and "|cff4fd1c5ON|r" or "OFF"))
    Print("  Startup chat message: " .. (db.showStartupMessage and "|cff4fd1c5ON|r" or "OFF"))
end

local function PrintHelp()
    Print("Commands:")
    Print("  |cffffff00/ts options|r - Open the TrackpadSteer panel under Options -> AddOns")
    Print("  |cffffff00/ts toggle|r - Toggle steering on/off")
    Print("  |cffffff00/ts key <key>|r - Set steer hold modifier: shift, lshift, rshift, alt, lalt, ralt, ctrl, lctrl, rctrl, none")
    Print("  |cffffff00/ts threshold <0-20>|r - Set steer drag threshold in px (0 = instant, default: 6; preserves Shift+Right-Click looting)")
    Print("  |cffffff00/ts camkey <key>|r - Set camera orbit hold modifier (same key options)")
    Print("  |cffffff00/ts flipkey <key>|r - Set 180° camera flip modifier (same key options)")
    Print("  |cffffff00/ts flipmode [tap|hold]|r - Set 180° flip mode: tap (toggle) or hold (look behind while held)")
    Print("  |cffffff00/ts flip|r - Flip the camera 180° immediately")
    Print("  |cffffff00/ts camspeed <0.2-5.0>|r - Adjust camera orbit sensitivity (default: 1.0)")
    Print("  |cffffff00/ts caminvert [x|y]|r - Invert camera left/right (x) or up/down (y)")
    Print("  |cffffff00/ts jump|r - Toggle allowing Jump while holding modifiers")
    Print("  |cffffff00/ts traps|r - Toggle blocking default modifier shortcuts (Ctrl+S, Ctrl+M, Ctrl+R, Shift+M, Alt+Z)")
    Print("  |cffffff00/ts uicheck|r - Toggle preserving Shift/Ctrl-click when hovering UI (chat, bags, etc.)")
    Print("  |cffffff00/ts autopause|r - Toggle auto-pause when menus/bags/chat open")
    Print("  |cffffff00/ts indicator|r - Toggle the on-screen status pill for Toggle Mode")
    Print("  |cffffff00/ts dot|r - Toggle the subtle center dot while steering")
    Print("  |cffffff00/ts startup|r - Toggle the startup chat message on login/reload")
    Print("  |cffffff00/ts reset|r - Reset all settings back to defaults")
    Print("  |cffffff00/ts enable|r / |cffffff00/ts disable|r - Enable or disable the addon")
    Print("  |cffffff00/ts status|r - Show current settings")
    Print("  Tip: You can also bind any regular key under |cffffff00Options -> Keybindings -> AddOns -> TrackpadSteer|r.")
end

SLASH_TRACKPADSTEER1 = "/ts"
SLASH_TRACKPADSTEER2 = "/trackpadsteer"

SlashCmdList["TRACKPADSTEER"] = function(rawInput)
    if not db then
        return
    end

    local input = (rawInput or ""):match("^%s*(.-)%s*$")
    local cmd, arg = input:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""
    arg = arg and arg:upper() or ""

    if cmd == "" or cmd == "help" then
        PrintStatus()
        PrintHelp()
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
        OpenSettingsPanel()
    elseif cmd == "status" then
        PrintStatus()
    elseif cmd == "toggle" then
        TrackpadSteer_Toggle()
    elseif cmd == "key" then
        if arg == "" or not MODIFIER_CONFIG[arg] then
            Print("Unknown key. Valid options: |cffffff00shift, lshift, rshift, alt, lalt, ralt, ctrl, lctrl, rctrl, none|r")
            return
        end
        wipe(heldModifiers)
        holdModifierActive = false
        holdModifierEngaged = false
        holdStartX, holdStartY = nil, nil
        db.holdKey = arg
        SyncSteering()
        UpdateMovementOverrides()
        NotifySettingChanged("holdKey")
        Print("Steer hold modifier set to |cffffff00" .. arg .. "|r (" .. MODIFIER_CONFIG[arg].label .. ").")
        if arg ~= "NONE" and arg == db.cameraKey then
            Print("|cffffc857Note:|r Camera modifier is also set to " .. arg .. ". Use |cffffff00/ts camkey|r to choose a different key.")
        end
    elseif cmd == "threshold" then
        local num = tonumber(arg)
        if not num or num < 0 or num > 20 then
            Print("Usage: |cffffff00/ts threshold <0 - 20>|r (current: " .. tostring(db.steerDragThreshold) .. " px)")
            return
        end
        db.steerDragThreshold = math.floor(num + 0.5)
        NotifySettingChanged("steerDragThreshold")
        Print("Steer drag threshold set to |cffffff00" .. tostring(db.steerDragThreshold) .. " px|r" .. (db.steerDragThreshold == 0 and " (instant)." or "."))
    elseif cmd == "camkey" then
        if arg == "" or not MODIFIER_CONFIG[arg] then
            Print("Unknown key. Valid options: |cffffff00shift, lshift, rshift, alt, lalt, ralt, ctrl, lctrl, rctrl, none|r")
            return
        end
        wipe(heldModifiers)
        cameraModifierActive = false
        db.cameraKey = arg
        SyncSteering()
        UpdateMovementOverrides()
        NotifySettingChanged("cameraKey")
        Print("Camera hold modifier set to |cffffff00" .. arg .. "|r (" .. MODIFIER_CONFIG[arg].label .. ").")
        if arg ~= "NONE" and arg == db.holdKey then
            Print("|cffffc857Note:|r Steer modifier is also set to " .. arg .. ". Use |cffffff00/ts key|r to choose a different key.")
        end
    elseif cmd == "flip" then
        TrackpadSteer_FlipCamera()
    elseif cmd == "flipkey" then
        if arg == "" or not MODIFIER_CONFIG[arg] then
            Print("Unknown key. Valid options: |cffffff00shift, lshift, rshift, alt, lalt, ralt, ctrl, lctrl, rctrl, none|r")
            return
        end
        wipe(heldModifiers)
        flipTapPending = false
        flipTapCancelled = false
        if flipHoldFlipped then
            flipHoldFlipped = false
            if FlipCameraYaw then
                FlipCameraYaw(180)
            end
        end
        db.flipKey = arg
        RefreshUpdateScript()
        NotifySettingChanged("flipKey")
        Print("Flip camera 180° modifier set to |cffffff00" .. arg .. "|r (" .. MODIFIER_CONFIG[arg].label .. ").")
        if arg ~= "NONE" and (arg == db.holdKey or arg == db.cameraKey) then
            Print("|cffffc857Note:|r " .. arg .. " is also assigned to another action. Consider choosing a distinct modifier.")
        end
    elseif cmd == "flipmode" then
        local targetMode
        if arg == "" then
            targetMode = (db.flipMode == "TAP") and "HOLD" or "TAP"
        elseif arg == "TAP" or arg == "TOGGLE" then
            targetMode = "TAP"
        elseif arg == "HOLD" then
            targetMode = "HOLD"
        else
            Print("Usage: |cffffff00/ts flipmode [tap|hold]|r (current: " .. db.flipMode .. ")")
            return
        end
        db.flipMode = targetMode
        flipTapPending = false
        flipTapCancelled = false
        if flipHoldFlipped then
            flipHoldFlipped = false
            if FlipCameraYaw then
                FlipCameraYaw(180)
            end
        end
        RefreshUpdateScript()
        NotifySettingChanged("flipMode")
        Print("Flip camera 180° mode set to |cffffff00" .. db.flipMode .. "|r" .. (db.flipMode == "HOLD" and " (hold to look behind, flips back on release)." or " (quick-tap toggle)."))
    elseif cmd == "camspeed" then
        local num = tonumber(arg)
        if not num or num < 0.2 or num > 5.0 then
            Print("Usage: |cffffff00/ts camspeed <0.2 - 5.0>|r (current: " .. string.format("%.2f", db.camSpeed) .. ")")
            return
        end
        db.camSpeed = num
        NotifySettingChanged("camSpeed")
        Print("Camera orbit speed set to |cffffff00" .. string.format("%.2f", db.camSpeed) .. "|r.")
    elseif cmd == "caminvert" then
        if arg == "" or arg == "X" or arg == "H" or arg == "LR" then
            db.camInvertX = not db.camInvertX
            NotifySettingChanged("camInvertX")
            Print("Camera horizontal (left/right) invert: " .. (db.camInvertX and "|cff4fd1c5ON|r" or "OFF"))
        elseif arg == "Y" or arg == "V" or arg == "UD" then
            db.camInvertY = not db.camInvertY
            NotifySettingChanged("camInvertY")
            Print("Camera vertical (up/down) invert: " .. (db.camInvertY and "|cff4fd1c5ON|r" or "OFF"))
        else
            Print("Usage: |cffffff00/ts caminvert x|r (left/right) or |cffffff00/ts caminvert y|r (up/down)")
        end
    elseif cmd == "jump" then
        db.allowJump = not db.allowJump
        UpdateMovementOverrides()
        NotifySettingChanged("allowJump")
        Print("Jump while holding modifiers: " .. (db.allowJump and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "traps" then
        db.guardModifierTraps = not db.guardModifierTraps
        UpdateMovementOverrides()
        NotifySettingChanged("guardModifierTraps")
        Print("Block default modifier shortcuts: " .. (db.guardModifierTraps and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "uicheck" then
        db.ignoreOverUI = not db.ignoreOverUI
        NotifySettingChanged("ignoreOverUI")
        Print("Preserve UI Shift/Ctrl-clicks when hovering UI: " .. (db.ignoreOverUI and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "autopause" then
        db.autoPause = not db.autoPause
        SyncSteering()
        NotifySettingChanged("autoPause")
        Print("Auto-pause in menus/bags/chat: " .. (db.autoPause and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "indicator" then
        db.showIndicator = not db.showIndicator
        UpdateIndicator()
        NotifySettingChanged("showIndicator")
        Print("Toggle indicator: " .. (db.showIndicator and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "dot" or cmd == "reticle" then
        db.showReticle = not db.showReticle
        UpdateReticle()
        NotifySettingChanged("showReticle")
        Print("Center dot while steering: " .. (db.showReticle and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "startup" then
        db.showStartupMessage = not db.showStartupMessage
        NotifySettingChanged("showStartupMessage")
        Print("Startup chat message: " .. (db.showStartupMessage and "|cff4fd1c5ON|r" or "|cffff6b6bOFF|r"))
    elseif cmd == "reset" then
        ResetDefaults()
    elseif cmd == "enable" then
        db.enabled = true
        SyncSteering()
        UpdateMovementOverrides()
        NotifySettingChanged("enabled")
        Print("|cff4fd1c5Enabled.|r")
    elseif cmd == "disable" then
        db.enabled = false
        SyncSteering()
        UpdateMovementOverrides()
        NotifySettingChanged("enabled")
        Print("|cffff6b6bDisabled.|r")
    else
        Print("Unknown command '" .. cmd .. "'. Type |cffffff00/ts help|r for usage.")
    end
end
