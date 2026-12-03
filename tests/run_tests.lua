-- Unit test suite for TrackpadSteer (runs with lua5.1)

package.path = "tests/?.lua;" .. package.path
local MockWoW = require("wow_mock")

local passed = 0
local failed = 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("  PASS  " .. name .. "\n")
    else
        failed = failed + 1
        io.write("  FAIL  " .. name .. "\n")
        io.write("        " .. tostring(err) .. "\n")
    end
end

local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("%s (expected %s, got %s)", msg or "Assertion failed", tostring(expected), tostring(actual)), 2)
    end
end

local function assertTrue(val, msg)
    if not val then
        error(msg or "Expected truthy value", 2)
    end
end

local function assertFalse(val, msg)
    if val then
        error(msg or "Expected falsy value", 2)
    end
end

io.write("Running TrackpadSteer unit tests...\n")

test("Initializes defaults and movement overrides on load", function()
    local env = MockWoW.create()
    env.loadAddon()

    assertEq(TrackpadSteerDB.holdKey, "SHIFT")
    assertEq(TrackpadSteerDB.cameraKey, "CTRL")
    assertEq(TrackpadSteerDB.flipKey, "ALT")
    assertEq(TrackpadSteerDB.flipMode, "TAP")
    assertEq(TrackpadSteerDB.steerDragThreshold, 6)
    assertEq(TrackpadSteerDB.camSpeed, 1.0)
    assertEq(TrackpadSteerDB.camInvertX, false)
    assertEq(TrackpadSteerDB.camInvertY, false)
    assertEq(TrackpadSteerDB.allowJump, true)
    assertEq(TrackpadSteerDB.guardModifierTraps, false)
    assertEq(TrackpadSteerDB.ignoreOverUI, true)
    assertEq(TrackpadSteerDB.autoPause, true)
    assertEq(TrackpadSteerDB.showReticle, false)
    assertEq(TrackpadSteerDB.showStartupMessage, true)
    assertEq(#env.chatMessages, 1, "Should print startup message by default")

    local ov = env.getOverrides()
    assertEq(ov["SHIFT-SPACE"], "JUMP", "SHIFT-SPACE should override to JUMP")
    assertEq(ov["CTRL-SPACE"], "JUMP", "CTRL-SPACE should override to JUMP")
    assertEq(ov["CTRL-S"], nil, "CTRL-S should remain unblocked by default so original shortcut works")
    assertEq(ov["CTRL-M"], nil, "CTRL-M should remain unblocked by default so original shortcut works")
    assertEq(ov["CTRL-R"], nil, "CTRL-R should remain unblocked by default")
    assertEq(ov["SHIFT-M"], nil, "SHIFT-M should remain unblocked by default")
    assertEq(ov["ALT-Z"], nil, "ALT-Z should remain unblocked by default")
end)

test("Hold Shift waits for drag threshold to preserve Shift+Right-Click looting, then steers", function()
    local env = MockWoW.create()
    env.loadAddon()

    assertFalse(env.mouselooking)
    env.pressModifier("LSHIFT")
    assertFalse(env.mouselooking, "Pressing LSHIFT alone should leave cursor free for Shift+Right-Click looting")

    -- Small jitter below threshold (< 6 px) should not engage mouselook
    env.dragCursor(4, 0)
    assertFalse(env.mouselooking, "Movement under threshold should not engage mouselook")

    -- Holding a mouse button while Shift-clicking a corpse prevents mouselook even with wobble
    env.mouseButtonDown = true
    env.dragCursor(12, 0)
    assertFalse(env.mouselooking, "Wobble while mouse button is held should not hijack Shift-click")
    env.mouseButtonDown = false

    -- Deliberate trackpad slide past threshold (>= 6 px) engages mouselook smoothly
    env.dragCursor(8, 0)
    assertTrue(env.mouselooking, "Sliding past drag threshold should start mouselook")

    env.releaseModifier("LSHIFT")
    assertFalse(env.mouselooking, "Releasing LSHIFT should stop mouselook")

    -- Setting threshold to 0 engages mouselook immediately on key-down
    env.slash("threshold 0")
    assertEq(TrackpadSteerDB.steerDragThreshold, 0)
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_DRAG_THRESHOLD")
    env.pressModifier("LSHIFT")
    assertTrue(env.mouselooking, "With threshold 0, LSHIFT should start mouselook immediately")
    env.releaseModifier("LSHIFT")
    assertFalse(env.mouselooking)
end)

test("Holding both LSHIFT and RSHIFT keeps steering until both are released", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.pressModifier("LSHIFT")
    env.dragCursor(10, 0)
    env.pressModifier("RSHIFT")
    assertTrue(env.mouselooking)

    env.releaseModifier("LSHIFT")
    assertTrue(env.mouselooking, "Should stay steering while RSHIFT is still held")

    env.releaseModifier("RSHIFT")
    assertFalse(env.mouselooking, "Should stop once both shifts are released")
end)

test("Ignores modifier steering while typing in chat or dragging an item", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.keyboardFocus = env.makeMockFrame("ChatFrame1EditBox", UIParent)
    env.pressModifier("LSHIFT")
    env.dragCursor(20, 0)
    assertFalse(env.mouselooking, "Should not steer while typing in chat")
    env.releaseModifier("LSHIFT")

    env.keyboardFocus = nil
    env.cursorInfo = "item"
    env.pressModifier("LSHIFT")
    env.dragCursor(20, 0)
    assertFalse(env.mouselooking, "Should not steer while dragging an item on cursor")
    env.releaseModifier("LSHIFT")
end)

test("Preserves Shift-click and Ctrl-click when hovering over UI frames", function()
    local env = MockWoW.create()
    env.loadAddon()

    local chatFrame = env.makeMockFrame("ChatFrame1", UIParent)
    env.mouseFoci = { chatFrame, WorldFrame }

    env.pressModifier("LSHIFT")
    env.dragCursor(20, 0)
    assertFalse(env.mouselooking, "Should not hijack Shift while hovering ChatFrame1")
    env.releaseModifier("LSHIFT")

    env.pressModifier("LCTRL")
    env.cursorX = 600
    env.tick(0.016)
    assertEq(env.viewState.left, nil, "Should not orbit camera when Ctrl pressed over ChatFrame1")
    assertEq(env.viewState.right, nil)
    env.releaseModifier("LCTRL")

    -- Toggle uicheck off -> steering should now activate even over UI
    env.slash("uicheck")
    assertEq(TrackpadSteerDB.ignoreOverUI, false)
    env.pressModifier("LSHIFT")
    env.dragCursor(10, 0)
    assertTrue(env.mouselooking, "With uicheck off, Shift should steer over UI")
    env.releaseModifier("LSHIFT")
end)

test("Still steers when cursor hovers over NamePlates or forbidden overlays", function()
    local env = MockWoW.create()
    env.loadAddon()

    local plateParent = env.makeMockFrame("NamePlate1", UIParent)
    local plateChild = env.makeMockFrame(nil, plateParent)
    env.mouseFoci = { plateChild, WorldFrame }

    env.pressModifier("LSHIFT")
    env.dragCursor(10, 0)
    assertTrue(env.mouselooking, "Hovering a NamePlate child should still steer")
    env.releaseModifier("LSHIFT")

    local forbidden = env.makeMockFrame("ForbiddenPlate", UIParent, { forbidden = true })
    env.mouseFoci = { forbidden, WorldFrame }

    env.pressModifier("LSHIFT")
    env.dragCursor(10, 0)
    assertTrue(env.mouselooking, "Hovering a forbidden frame should not error and should steer")
    env.releaseModifier("LSHIFT")
end)

test("Recovers cleanly if OS swallows key-up event (Cmd+Tab)", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.pressModifier("LSHIFT")
    env.dragCursor(10, 0)
    assertTrue(env.mouselooking)

    -- Simulate OS releasing Shift without firing MODIFIER_STATE_CHANGED
    env.modifiers.LSHIFT = false
    env.tick(0.06)
    assertFalse(env.mouselooking, "OnUpdate safety check should stop mouselook")
end)

test("Defers override binding changes during combat lockdown", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.inCombat = true
    env.slash("key alt")
    assertEq(TrackpadSteerDB.holdKey, "ALT")
    -- Still has old overrides until combat ends
    assertEq(env.getOverrides()["ALT-SPACE"], nil)

    env.inCombat = false
    env.fireEvent("PLAYER_REGEN_ENABLED")
    assertEq(env.getOverrides()["ALT-SPACE"], "JUMP", "ALT-SPACE override should apply after leaving combat")
    assertEq(env.getOverrides()["SHIFT-SPACE"], nil, "Old SHIFT-SPACE override should be cleared")
end)

test("Opt-in modifier shortcut blocking redirects defaults without overwriting custom binds", function()
    local env = MockWoW.create()
    env.bindingActions["CTRL-S"] = "ACTIONBUTTON5"
    env.bindingActions["CTRL-M"] = "MACRO MyMount"
    env.loadAddon()

    -- Off by default: original shortcuts remain untouched
    assertEq(env.getOverrides()["CTRL-R"], nil)
    assertEq(env.getOverrides()["SHIFT-M"], nil)
    assertEq(env.getOverrides()["CTRL-SPACE"], "JUMP", "CTRL-SPACE jump override should still apply")

    -- Enable blocking via /ts traps
    env.slash("traps")
    assertEq(TrackpadSteerDB.guardModifierTraps, true)
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_GUARD_TRAPS")
    assertEq(env.getOverrides()["CTRL-S"], nil, "Custom CTRL-S keybind should not be overridden")
    assertEq(env.getOverrides()["CTRL-M"], nil, "Custom CTRL-M keybind should not be overridden")
    assertEq(env.getOverrides()["CTRL-R"], "REPLY", "Default CTRL-R should be redirected when enabled")
    assertEq(env.getOverrides()["SHIFT-M"], "TOGGLEWORLDMAP", "Default SHIFT-M should be redirected when enabled")

    -- Switching steer key to ALT blocks ALT-Z and drops SHIFT-M
    env.slash("key alt")
    assertEq(env.getOverrides()["ALT-Z"], "TOGGLESHEATH", "ALT-Z should be blocked when ALT is active")
    assertEq(env.getOverrides()["SHIFT-M"], nil, "SHIFT-M should clear when SHIFT is no longer active")

    -- Turning traps back off clears all shortcut overrides while keeping jump override
    env.slash("traps")
    assertEq(TrackpadSteerDB.guardModifierTraps, false)
    assertEq(env.getOverrides()["ALT-Z"], nil, "ALT-Z should clear when disabled")
    assertEq(env.getOverrides()["CTRL-R"], nil, "CTRL-R should clear when disabled")
    assertEq(env.getOverrides()["ALT-SPACE"], "JUMP", "Jump override should remain active")
end)

test("Toggle mode auto-pauses for menus/bags/chat and resumes on close", function()
    local env = MockWoW.create()
    env.loadAddon()

    local indicator = env.frames["TrackpadSteerIndicator"]

    TrackpadSteer_Toggle()
    assertTrue(env.mouselooking, "Toggle ON should start mouselook")
    assertTrue(indicator:IsShown(), "Indicator should show while toggle is ON")

    -- Pressing and releasing Shift while toggled ON should not stop toggle mode
    env.pressModifier("LSHIFT")
    env.releaseModifier("LSHIFT")
    assertTrue(env.mouselooking, "Releasing Shift should not break Toggle Mode")

    -- Opening WorldMapFrame pauses steering
    WorldMapFrame:Show()
    env.tick(0.06)
    assertFalse(env.mouselooking, "WorldMapFrame should pause toggle steering")
    assertTrue(indicator._text:find("PAUSED") ~= nil, "Indicator should display PAUSED")

    -- Closing WorldMapFrame resumes steering
    WorldMapFrame:Hide()
    env.tick(0.06)
    assertTrue(env.mouselooking, "Closing WorldMapFrame should resume toggle steering")

    TrackpadSteer_Toggle()
    assertFalse(env.mouselooking, "Toggle OFF should stop mouselook")
    assertFalse(indicator:IsShown(), "Indicator should hide when toggle is OFF")
end)

test("Control camera orbit tracks cursor direction, invert X/Y, and stops cleanly", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.cursorX, env.cursorY = 500, 500
    env.pressModifier("LCTRL")

    -- Slide right (+dx) -> MoveViewLeftStart so view pans right (matching mouse drag)
    env.cursorX = 520
    env.tick(0.016)
    assertTrue(env.viewState.left ~= nil and env.viewState.left > 0, "Dragging right should call MoveViewLeftStart")
    assertEq(env.viewState.right, nil)

    -- Slide left (-dx) -> stops Left and starts Right
    env.cursorX = 500
    env.tick(0.016)
    assertEq(env.viewState.left, nil)
    assertTrue(env.viewState.right ~= nil and env.viewState.right > 0, "Dragging left should call MoveViewRightStart")

    -- Stop moving finger -> stops all camera movement
    env.tick(0.016)
    assertEq(env.viewState.left, nil)
    assertEq(env.viewState.right, nil)

    -- Slide up (+dy) -> MoveViewUpStart
    env.cursorY = 520
    env.tick(0.016)
    assertTrue(env.viewState.up ~= nil and env.viewState.up > 0, "Dragging up should call MoveViewUpStart")
    assertEq(env.viewState.down, nil)

    -- Invert X and Y
    env.slash("caminvert x")
    env.slash("caminvert y")
    assertEq(TrackpadSteerDB.camInvertX, true)
    assertEq(TrackpadSteerDB.camInvertY, true)

    env.cursorX = 540
    env.cursorY = 540
    env.tick(0.016)
    assertTrue(env.viewState.right ~= nil and env.viewState.right > 0, "Inverted X: dragging right should call MoveViewRightStart")
    assertTrue(env.viewState.down ~= nil and env.viewState.down > 0, "Inverted Y: dragging up should call MoveViewDownStart")

    -- Releasing Ctrl stops camera orbit immediately
    env.releaseModifier("LCTRL")
    assertEq(env.viewState.left, nil)
    assertEq(env.viewState.right, nil)
    assertEq(env.viewState.up, nil)
    assertEq(env.viewState.down, nil)

    -- Holding a mouse button while holding Ctrl pauses orbit (preserves Ctrl+Right-Click looting)
    env.pressModifier("LCTRL")
    env.mouseButtonDown = true
    env.dragCursor(40, 20)
    assertEq(env.viewState.left, nil, "Camera should not orbit while mouse button is held")
    assertEq(env.viewState.right, nil)
    assertEq(env.viewState.up, nil)
    assertEq(env.viewState.down, nil)
    env.mouseButtonDown = false
    env.releaseModifier("LCTRL")
end)

test("Hold bindings and slash commands work and migrate legacy camInvert", function()
    local env = MockWoW.create({
        savedDB = { camInvert = true },
    })
    env.loadAddon()

    assertEq(TrackpadSteerDB.camInvertY, true, "Legacy camInvert should migrate to camInvertY")
    assertEq(TrackpadSteerDB.camInvert, nil, "Legacy camInvert key should be cleaned up")

    TrackpadSteer_OnHoldBinding("down")
    assertTrue(env.mouselooking)
    TrackpadSteer_OnHoldBinding("up")
    assertFalse(env.mouselooking)

    env.slash("camspeed 2.5")
    assertEq(TrackpadSteerDB.camSpeed, 2.5)
    env.slash("camspeed 99")
    assertEq(TrackpadSteerDB.camSpeed, 2.5, "Out-of-range camspeed should be rejected")

    env.slash("disable")
    assertEq(TrackpadSteerDB.enabled, false)
    env.pressModifier("LSHIFT")
    assertFalse(env.mouselooking, "Disabled addon should not steer")
    env.releaseModifier("LSHIFT")

    env.slash("enable")
    assertEq(TrackpadSteerDB.enabled, true)
end)

test("PLAYER_LEAVING_WORLD resets steering, toggle, and camera orbit", function()
    local env = MockWoW.create()
    env.loadAddon()

    TrackpadSteer_Toggle()
    assertTrue(env.mouselooking)

    env.fireEvent("PLAYER_LEAVING_WORLD")
    assertFalse(env.mouselooking)
    assertFalse(env.frames["TrackpadSteerIndicator"]:IsShown())
end)

test("Native Options panel registers all controls, applies changes, and syncs with /ts", function()
    local env = MockWoW.create()
    env.loadAddon()

    assertEq(#env.settings.registeredCategories, 1, "Should register TrackpadSteer settings category")
    assertEq(env.settings.registeredCategories[1].name, "TrackpadSteer")
    assertEq(#env.settings.controls, 16, "Should register all 16 option controls")
    assertEq(#env.settings.buttons, 1, "Should register Reset to Defaults button in Options panel")
    assertEq(env.settings.buttons[1].buttonText, "Reset to Defaults")

    -- Dropdown options should list all 10 modifier keys
    local holdCtrl
    local sliderCtrl
    for i = 1, #env.settings.controls do
        local c = env.settings.controls[i]
        if c.setting.variable == "TRACKPADSTEER_HOLD_KEY" then
            holdCtrl = c
        elseif c.setting.variable == "TRACKPADSTEER_CAM_SPEED" then
            sliderCtrl = c
        end
    end
    assertTrue(holdCtrl ~= nil, "Hold key dropdown should exist")
    local opts = holdCtrl.optionsFn()
    assertEq(#opts, 10, "Modifier dropdown should have 10 choices")
    assertEq(opts[1].value, "SHIFT")
    assertEq(opts[10].value, "NONE")

    -- Changing hold key via Options panel updates DB and movement overrides
    env.settings.byVar["TRACKPADSTEER_HOLD_KEY"].set("ALT")
    assertEq(TrackpadSteerDB.holdKey, "ALT")
    assertEq(env.getOverrides()["ALT-SPACE"], "JUMP")

    -- Slider rounds floating-point drift and clamps bounds; formatter formats cleanly
    assertTrue(sliderCtrl ~= nil, "Camera speed slider should exist")
    env.settings.byVar["TRACKPADSTEER_CAM_SPEED"].set(1.1000000238419)
    assertEq(TrackpadSteerDB.camSpeed, 1.1)
    env.settings.byVar["TRACKPADSTEER_CAM_SPEED"].set(99)
    assertEq(TrackpadSteerDB.camSpeed, 5.0)
    assertEq(sliderCtrl.sliderOptions.formatters.RIGHT(1.1000000238419), "1.1")

    -- Disabling via Options panel clears overrides and blocks steering
    env.settings.byVar["TRACKPADSTEER_ENABLED"].set(false)
    assertEq(TrackpadSteerDB.enabled, false)
    assertEq(env.getOverrides()["ALT-SPACE"], nil)

    -- /ts options and /ts config open the registered category
    env.slash("options")
    assertEq(env.settings.openedCategoryID, env.settings.registeredCategories[1]:GetID())

    -- Slash commands notify Blizzard Settings so the panel stays in sync
    env.slash("enable")
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_ENABLED")
end)

test("Startup chat message can be disabled via setting and /ts startup", function()
    local env = MockWoW.create({
        savedDB = { showStartupMessage = false },
    })
    env.loadAddon()

    assertEq(TrackpadSteerDB.showStartupMessage, false)
    assertEq(#env.chatMessages, 0, "Should not print startup message when disabled")

    env.slash("startup")
    assertEq(TrackpadSteerDB.showStartupMessage, true)
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_STARTUP_MSG")
end)

test("Alt flips camera 180 on quick tap release while preserving Alt+Right-Click looting and long holds", function()
    local env = MockWoW.create()
    env.loadAddon()

    -- Quick tap LALT (press -> brief tick -> release) flips camera 180 once on release
    env.pressModifier("LALT")
    assertEq(#env.cameraFlips, 0, "Pressing LALT alone should wait for release so Alt+Click works")
    env.tick(0.08)
    env.pressModifier("RALT")
    env.releaseModifier("RALT")
    assertEq(#env.cameraFlips, 0, "Should not flip until all Alt keys are released")
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 1, "Releasing quick Alt tap should flip camera once")
    assertEq(env.cameraFlips[1], 180)
    assertEq(env.frames["TrackpadSteerFrame"]:GetScript("OnUpdate"), nil, "OnUpdate should detach when idle")

    -- Alt+Right-Click on a corpse cancels the flip even if released quickly
    env.pressModifier("LALT")
    env.mouseButtonDown = true
    env.tick(0.05)
    env.mouseButtonDown = false
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 1, "Clicking while holding Alt should cancel camera flip")

    -- Holding Alt longer than tap window (> 0.35s) cancels flip and detaches OnUpdate
    env.pressModifier("LALT")
    env.tick(0.40)
    assertEq(env.frames["TrackpadSteerFrame"]:GetScript("OnUpdate"), nil, "Expired Alt hold should detach OnUpdate")
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 1, "Long Alt hold should not flip camera on release")

    -- Typing in chat blocks Alt flip (e.g. macOS Option+3 for pound sign)
    env.keyboardFocus = env.makeMockFrame("ChatFrame1EditBox", UIParent)
    env.pressModifier("LALT")
    env.tick(0.05)
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 1, "Alt should not flip camera while typing in chat")
    env.keyboardFocus = nil

    -- Hovering UI blocks Alt flip so Alt-click works normally
    local chatFrame = env.makeMockFrame("ChatFrame1", UIParent)
    env.mouseFoci = { chatFrame, WorldFrame }
    env.pressModifier("LALT")
    env.tick(0.05)
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 1, "Alt should not flip camera when hovering ChatFrame1")

    -- While actively mouselooking (Shift held + dragged), quick Alt tap STILL flips even if hidden cursor was over UI
    env.mouseFoci = { WorldFrame }
    env.pressModifier("LSHIFT")
    env.dragCursor(10, 0)
    assertTrue(env.mouselooking)
    env.mouseFoci = { chatFrame, WorldFrame }
    env.pressModifier("LALT")
    env.tick(0.05)
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 2, "Alt tap should still flip camera while actively steering")
    env.releaseModifier("LSHIFT")
    env.mouseFoci = { WorldFrame }

    -- /ts flip and TrackpadSteer_FlipCamera() trigger flip immediately; /ts flipkey none disables modifier flip
    env.slash("flip")
    assertEq(#env.cameraFlips, 3)
    TrackpadSteer_FlipCamera()
    assertEq(#env.cameraFlips, 4)

    env.slash("flipkey none")
    assertEq(TrackpadSteerDB.flipKey, "NONE")
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_FLIP_KEY")
    env.pressModifier("LALT")
    env.tick(0.05)
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 4, "Alt should not flip when flipKey is NONE")
end)

test("Flip camera HOLD mode looks behind while held, flips back on release, and recovers from Cmd+Tab", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.slash("flipmode hold")
    assertEq(TrackpadSteerDB.flipMode, "HOLD")
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_FLIP_MODE")

    -- Holding LALT flips 180 immediately; pressing/releasing RALT while LALT is held keeps it flipped; releasing LALT flips back
    env.pressModifier("LALT")
    assertEq(#env.cameraFlips, 1, "HOLD mode should flip immediately on press")
    env.pressModifier("RALT")
    env.releaseModifier("RALT")
    assertEq(#env.cameraFlips, 1, "Releasing RALT while LALT is still held should stay looking behind")
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 2, "Releasing last Alt key should flip back forward")
    assertEq(env.frames["TrackpadSteerFrame"]:GetScript("OnUpdate"), nil, "OnUpdate should detach when idle")

    -- Ignored press (typing in chat or hovering UI) does not flip on press OR release
    env.keyboardFocus = env.makeMockFrame("ChatFrame1EditBox", UIParent)
    env.pressModifier("LALT")
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 2, "Should not flip while typing in chat")
    env.keyboardFocus = nil

    -- Cmd+Tab drops Alt key-up -> OnUpdate safety poll flips camera back and detaches
    env.pressModifier("LALT")
    assertEq(#env.cameraFlips, 3)
    env.modifiers.LALT = false
    env.tick(0.06)
    assertEq(#env.cameraFlips, 4, "Cmd+Tab recovery should flip camera back forward")
    assertEq(env.frames["TrackpadSteerFrame"]:GetScript("OnUpdate"), nil, "OnUpdate should detach after recovery")

    -- Regular keybinding respects HOLD mode on down/up
    TrackpadSteer_OnFlipBinding("down")
    assertEq(#env.cameraFlips, 5)
    TrackpadSteer_OnFlipBinding("up")
    assertEq(#env.cameraFlips, 6)

    -- Toggling back to TAP with /ts flipmode (no args)
    env.slash("flipmode")
    assertEq(TrackpadSteerDB.flipMode, "TAP")
    TrackpadSteer_OnFlipBinding("down")
    TrackpadSteer_OnFlipBinding("up")
    assertEq(#env.cameraFlips, 7, "TAP mode keybind should flip only once on down")
end)

test("Ground-targeted spells (SpellIsTargeting) pause toggle steering and block modifier hijacking", function()
    local env = MockWoW.create()
    env.loadAddon()

    -- Aiming a ground-targeted spell blocks hold steering, camera orbit, and flip
    env.spellTargeting = true
    env.pressModifier("LSHIFT")
    env.dragCursor(20, 0)
    assertFalse(env.mouselooking, "Should not steer while aiming a ground-targeted spell")
    env.releaseModifier("LSHIFT")

    env.pressModifier("LCTRL")
    env.dragCursor(20, 0)
    assertEq(env.viewState.left, nil, "Should not orbit camera while aiming a ground-targeted spell")
    env.releaseModifier("LCTRL")

    env.pressModifier("LALT")
    env.tick(0.05)
    env.releaseModifier("LALT")
    assertEq(#env.cameraFlips, 0, "Should not flip camera while aiming a ground-targeted spell")

    -- Toggle Mode pauses when SpellIsTargeting() becomes true and resumes once placed
    env.spellTargeting = false
    TrackpadSteer_Toggle()
    assertTrue(env.mouselooking)
    env.spellTargeting = true
    env.tick(0.06)
    assertFalse(env.mouselooking, "Toggle mode should pause while aiming a ground-targeted spell")
    env.spellTargeting = false
    env.tick(0.06)
    assertTrue(env.mouselooking, "Toggle mode should resume after ground-targeted spell finishes")
end)

test("Optional center dot shows only while steering is active and hides on release", function()
    local env = MockWoW.create()
    env.loadAddon()

    local reticle = env.frames["TrackpadSteerReticle"]
    assertFalse(reticle:IsShown(), "Center dot should be hidden by default")

    -- Enable via /ts dot
    env.slash("dot")
    assertEq(TrackpadSteerDB.showReticle, true)
    assertEq(env.settings.notified[#env.settings.notified], "TRACKPADSTEER_SHOW_RETICLE")
    assertFalse(reticle:IsShown(), "Center dot should stay hidden when not steering")

    -- Holding Shift + dragging past threshold shows center dot; releasing hides it
    env.pressModifier("LSHIFT")
    assertFalse(reticle:IsShown(), "Center dot should stay hidden while waiting for drag threshold")
    env.dragCursor(10, 0)
    assertTrue(reticle:IsShown(), "Center dot should show while steering is active")
    env.releaseModifier("LSHIFT")
    assertFalse(reticle:IsShown(), "Center dot should hide once steering stops")
end)

test("Reset to defaults works via /ts reset and Options panel Reset button", function()
    local env = MockWoW.create()
    env.loadAddon()

    env.slash("key alt")
    env.slash("camkey shift")
    env.slash("flipmode hold")
    env.slash("camspeed 3.5")
    env.slash("threshold 12")
    env.slash("traps")
    env.slash("dot")
    env.slash("startup")
    assertEq(TrackpadSteerDB.holdKey, "ALT")
    assertEq(TrackpadSteerDB.camSpeed, 3.5)
    assertEq(TrackpadSteerDB.showReticle, true)

    -- Reset via /ts reset
    env.slash("reset")
    assertEq(TrackpadSteerDB.holdKey, "SHIFT")
    assertEq(TrackpadSteerDB.cameraKey, "CTRL")
    assertEq(TrackpadSteerDB.flipKey, "ALT")
    assertEq(TrackpadSteerDB.flipMode, "TAP")
    assertEq(TrackpadSteerDB.camSpeed, 1.0)
    assertEq(TrackpadSteerDB.steerDragThreshold, 6)
    assertEq(TrackpadSteerDB.guardModifierTraps, false)
    assertEq(TrackpadSteerDB.showReticle, false)
    assertEq(TrackpadSteerDB.showStartupMessage, true)
    assertEq(env.getOverrides()["SHIFT-SPACE"], "JUMP")

    -- Modify again and reset via Options panel button click handler
    env.slash("camspeed 2.5")
    env.slash("dot")
    env.settings.buttons[1].onClick()
    assertEq(TrackpadSteerDB.camSpeed, 1.0)
    assertEq(TrackpadSteerDB.showReticle, false)
end)

io.write(string.format("\nResults: %d passed, %d failed\n", passed, failed))
if failed > 0 then
    os.exit(1)
end
