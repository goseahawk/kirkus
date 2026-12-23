-- Keyboard shortcuts, following Plasma's defaults where Plasma has one.
-- Change or add your own in ~/.config/kirkshell/hyprland.lua.

local K = kirkshell

local function global(name)
    return hl.dsp.global("kirkshell:" .. name)
end

local function run(cmd)
    return function() return K.run(cmd) end
end

local locked = { locked = true }
local repeating = { locked = true, repeating = true }

-- Applications ---------------------------------------------------------
-- Meta on its own opens the launcher when the key comes back up, so
-- Meta+E and the other Meta shortcuts don't open it too.
hl.bind("SUPER + Super_L", global("launcher-key"), { release = true, description = "Application launcher" })
hl.bind("SUPER + Super_R", global("launcher-key"), { release = true, description = "Application launcher" })
hl.bind("ALT + F1", global("launcher"), { description = "Application launcher" })
hl.bind("ALT + space", global("search"), { description = "Search" })
hl.bind("ALT + F2", global("search"), { description = "Search" })
hl.bind("XF86Search", global("search"), { description = "Search" })
-- (the file manager and terminal chosen in Kirkshell Settings: Dolphin and
-- Konsole unless you changed them)
hl.bind("SUPER + E", run("files"), { description = "File manager" })
hl.bind("CTRL + ALT + T", run("terminal"), { description = "Terminal" })
hl.bind("CTRL + Escape", hl.dsp.exec_cmd("plasma-systemmonitor"), { description = "System Monitor" })
hl.bind("SUPER + period", hl.dsp.exec_cmd("plasma-emojier"), { description = "Emoji selector" })
hl.bind("SUPER + V", global("clipboard"), { description = "Clipboard history" })
hl.bind("SUPER + N", global("notifications"), { description = "Notifications" })

-- Session --------------------------------------------------------------
hl.bind("SUPER + L", run("lock"), { locked = true, description = "Lock screen" })
hl.bind("CTRL + ALT + Delete", global("logout"), { description = "Log out, restart or shut down" })
-- (what the power button does is chosen in Kirkshell Settings > Power)
hl.bind("XF86PowerOff", global("power-button"), { locked = true, description = "Power button" })

-- Windows --------------------------------------------------------------
hl.bind("ALT + F4", hl.dsp.window.close(), { description = "Close window" })
hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Close window" })
hl.bind("CTRL + ALT + Escape", hl.dsp.exec_cmd("hyprctl kill"), { description = "Kill a window" })
-- (Meta+F and Meta+Page Up do what the maximize button on title bars does)
hl.bind("SUPER + F", function() return K.toggle_maximize() end, { description = "Maximize window" })
hl.bind("SUPER + Page_Up", function() return K.toggle_maximize() end, { description = "Maximize window" })
hl.bind("SUPER + Page_Down", function() return K.minimize() end, { description = "Minimize window" })
hl.bind("SUPER + D", function() return K.show_desktop() end, { description = "Show desktop" })
hl.bind("SUPER + W", function() return K.overview() end, { description = "Show all windows" })
-- (the Mission Control key on Apple keyboards)
hl.bind("XF86LaunchA", function() return K.overview() end, { description = "Show all windows" })
hl.bind("SUPER + T", hl.dsp.window.float({ action = "toggle" }), { description = "Float or tile window" })
hl.bind("SUPER + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Fullscreen window" })
hl.bind("SUPER + J", hl.dsp.layout("togglesplit"), { description = "Split the other way" })

-- Alt+Tab window switcher. While it is open, Alt+Tab moves on and letting
-- go of Alt picks the window.
hl.bind("ALT + Tab", function()
    hl.dispatch(global("switcher-next"))
    hl.dispatch(hl.dsp.submap("kirkshell-switcher"))
end, { description = "Switch windows" })
hl.bind("ALT + SHIFT + Tab", function()
    hl.dispatch(global("switcher-prev"))
    hl.dispatch(hl.dsp.submap("kirkshell-switcher"))
end, { description = "Switch windows (backwards)" })

hl.define_submap("kirkshell-switcher", function()
    local function finish(action)
        return function()
            hl.dispatch(global(action))
            hl.dispatch(hl.dsp.submap("reset"))
        end
    end
    hl.bind("ALT + Tab", global("switcher-next"))
    hl.bind("ALT + SHIFT + Tab", global("switcher-prev"))
    hl.bind("ALT + Right", global("switcher-next"))
    hl.bind("ALT + Left", global("switcher-prev"))
    hl.bind("Alt_L", finish("switcher-accept"), { release = true, ignore_mods = true })
    hl.bind("Alt_R", finish("switcher-accept"), { release = true, ignore_mods = true })
    hl.bind("ALT + Return", finish("switcher-accept"))
    hl.bind("ALT + Escape", finish("switcher-cancel"))
    hl.bind("Escape", finish("switcher-cancel"))
end)

-- Snap windows to half or a quarter of the screen (Meta+arrows, Plasma's
-- quick tiling) and move the focus with Meta+Alt+arrows (Plasma's "Switch
-- to window" shortcuts).
for key, dir in pairs({ Left = "left", Right = "right", Up = "up", Down = "down" }) do
    hl.bind("SUPER + " .. key, function() return K.quick_tile(dir) end, { description = "Snap window " .. dir })
    hl.bind("SUPER + ALT + " .. key, hl.dsp.focus({ direction = dir }), { description = "Focus window " .. dir })
end
hl.bind("SUPER + SHIFT + Left", hl.dsp.window.move({ monitor = "-1" }), { description = "Window to previous screen" })
hl.bind("SUPER + SHIFT + Right", hl.dsp.window.move({ monitor = "+1" }), { description = "Window to next screen" })

-- Drag with Meta + left mouse button to move, right button to resize.
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Virtual desktops ----------------------------------------------------
for i = 1, 4 do
    hl.bind("CTRL + F" .. i, function() return K.to_desktop(i) end, { description = "Switch to desktop " .. i })
end
for i = 1, 9 do
    hl.bind("SUPER + SHIFT + " .. i, function() return K.to_desktop(i, true) end, { description = "Window to desktop " .. i })
    -- Meta+1..9 opens or switches to the matching app on the panel, as in Plasma
    hl.bind("SUPER + " .. i, global("task-" .. i), { description = "App " .. i .. " on the panel" })
end
hl.bind("CTRL + SUPER + Left", function() return K.desktop_step(-1) end, { description = "Previous desktop" })
hl.bind("CTRL + SUPER + Right", function() return K.desktop_step(1) end, { description = "Next desktop" })
hl.bind("CTRL + SUPER + SHIFT + Left", function() return K.desktop_step(-1, true) end, { description = "Window to previous desktop" })
hl.bind("CTRL + SUPER + SHIFT + Right", function() return K.desktop_step(1, true) end, { description = "Window to next desktop" })
hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Kirkshell Settings at its Displays page (Plasma: Meta+P switches screens)
hl.bind("SUPER + P", global("display-settings"), { description = "Display settings" })
hl.bind("XF86Display", global("display-settings"), { description = "Display settings" })

-- Keyboard layout (Plasma: Meta+Alt+K)
hl.bind("SUPER + ALT + K", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"), { description = "Next keyboard layout" })

-- Screenshots (saved in Pictures/Screenshots and copied) ----------------
hl.bind("Print", run("screenshot region"), { description = "Screenshot of an area" })
hl.bind("SHIFT + Print", run("screenshot screen"), { description = "Screenshot of the whole screen" })
hl.bind("SUPER + Print", run("screenshot window"), { description = "Screenshot of the active window" })
hl.bind("SUPER + SHIFT + Print", run("screenshot region"), { description = "Screenshot of an area" })
hl.bind("SUPER + SHIFT + S", run("screenshot region"), { description = "Screenshot of an area" })

-- Volume, brightness and media keys (work on the lock screen too) -------
hl.bind("XF86AudioRaiseVolume", function()
    hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+")
    hl.dispatch(global("osd-volume"))
end, repeating)
hl.bind("XF86AudioLowerVolume", function()
    hl.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-")
    hl.dispatch(global("osd-volume"))
end, repeating)
hl.bind("XF86AudioMute", function()
    hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
    hl.dispatch(global("osd-volume"))
end, locked)
hl.bind("XF86AudioMicMute", function()
    hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")
    hl.dispatch(global("osd-mic"))
end, locked)
hl.bind("XF86MonBrightnessUp", run("brightness up"), repeating)
hl.bind("XF86MonBrightnessDown", run("brightness down"), repeating)
hl.bind("XF86KbdBrightnessUp", run("kbd-brightness up"), repeating)
hl.bind("XF86KbdBrightnessDown", run("kbd-brightness down"), repeating)
hl.bind("XF86AudioPlay", global("media-play-pause"), locked)
hl.bind("XF86AudioPause", global("media-play-pause"), locked)
hl.bind("XF86AudioNext", global("media-next"), locked)
hl.bind("XF86AudioPrev", global("media-previous"), locked)
hl.bind("XF86AudioStop", global("media-stop"), locked)
