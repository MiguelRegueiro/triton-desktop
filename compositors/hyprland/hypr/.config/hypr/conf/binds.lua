-- Keyboard and mouse bindings.

local vars = require("conf.vars")
local shortcuts = require("conf.keyboard-shortcuts")
local workspaces = require("conf.workspaces")

hl.define_submap("triton-shortcut-capture", function()
    hl.bind("Escape", hl.dsp.submap("reset"))
end)

local main_mod = vars.main_mod
local terminal = vars.terminal
local file_manager = vars.file_manager
local menu = vars.menu
local clipboard_menu = vars.clipboard_menu
local wallpaper_menu = vars.wallpaper_menu
local power_menu = vars.power_menu
local snap = vars.snap
-- While TTS is audibly reading this pauses it; otherwise use normal MPRIS
-- play/pause for the user's media player.
local tts_or_media_toggle = "~/.config/hypr/scripts/ttsctl media-toggle"

-- Overview, app search, and launchers.
local function bind_super_launcher()
    hl.bind(main_mod .. " + Super_L", hl.dsp.exec_cmd(menu), { release = true })
    hl.bind(main_mod .. " + Super_R", hl.dsp.exec_cmd(menu), { release = true })
end

bind_super_launcher()
hl.bind(shortcuts.get("launcher"), hl.dsp.exec_cmd(menu))

hl.bind(main_mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(main_mod .. " + SHIFT + Return", hl.dsp.exec_cmd(terminal .. " -e fish -ic 'runin; exec fish'"))
hl.bind(main_mod .. " + E", hl.dsp.exec_cmd(file_manager))
hl.bind(main_mod .. " + B", hl.dsp.exec_cmd("flatpak run app.zen_browser.zen"))
hl.bind(main_mod .. " + R", hl.dsp.exec_cmd(terminal .. " -e btop"))
hl.bind(main_mod .. " + W", hl.dsp.exec_cmd(terminal .. " -e fish -ic 'env ANI_CLI_PLAYER=enzo-mpv ANI_CLI_NO_DETACH=1 anitrack; exec fish'"))
hl.bind(main_mod .. " + SHIFT + W", hl.dsp.exec_cmd(wallpaper_menu))
hl.bind(main_mod .. " + F9", hl.dsp.exec_cmd("~/.local/bin/normcap-launch"))

-- Window management.
hl.bind(main_mod .. " + Q", hl.dsp.window.close())
hl.bind("ALT + F4", hl.dsp.window.close())
hl.bind(main_mod .. " + H", hl.dsp.window.move({ workspace = "special:minimized" }))
hl.bind(main_mod .. " + SHIFT + H", hl.dsp.workspace.toggle_special("minimized"))
hl.bind(main_mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(main_mod .. " + Up", hl.dsp.focus({ direction = "up" }))
hl.bind(main_mod .. " + Down", hl.dsp.focus({ direction = "down" }))
hl.bind("ALT + F5", hl.dsp.exec_cmd(snap .. " restore"))
hl.bind(main_mod .. " + Left", hl.dsp.focus({ direction = "left" }))
hl.bind(main_mod .. " + Right", hl.dsp.focus({ direction = "right" }))
hl.bind(main_mod .. " + CTRL + F", hl.dsp.window.float({ action = "toggle" }))

-- Cycle window focus.
hl.bind("ALT + Escape", hl.dsp.window.cycle_next())
hl.bind("ALT + SHIFT + Escape", hl.dsp.window.cycle_next({ next = false }))

-- Move and resize submaps.
local function bind_window_mode_exits()
    hl.bind("Return", hl.dsp.submap("reset"))
    hl.bind("Escape", hl.dsp.submap("reset"))

    -- Arm the launcher on release before resetting on press. This keeps
    -- the first Super tap and lets the rest of a chord use the default map.
    bind_super_launcher()
    hl.bind("Super_L", hl.dsp.submap("reset"), { ignore_mods = true })
    hl.bind("Super_R", hl.dsp.submap("reset"), { ignore_mods = true })

    -- Leave the mode when typing resumes and pass the key to the app.
    hl.bind("catchall", hl.dsp.submap("reset"), { ignore_mods = true, non_consuming = true })
end

hl.bind("ALT + F7", hl.dsp.submap("move"))
hl.define_submap("move", function()
    hl.bind("Left", hl.dsp.window.move({ x = -40, y = 0, relative = true }))
    hl.bind("Right", hl.dsp.window.move({ x = 40, y = 0, relative = true }))
    hl.bind("Up", hl.dsp.window.move({ x = 0, y = -40, relative = true }))
    hl.bind("Down", hl.dsp.window.move({ x = 0, y = 40, relative = true }))
    bind_window_mode_exits()
end)

-- keep_aspect_ratio only covers mouse drags. Resize PiP in whole 16:9
-- units and anchor its nearest corner so the video stays on screen.
local function anchor_axis(start, length, new_length, low, high)
    if start - low >= high - (start + length) then
        start = start + length - new_length
    end
    return math.max(low, math.min(start, high - new_length))
end

local function resize_pip(window, direction)
    local monitor = window.monitor
    local width, height = monitor.width, monitor.height
    if monitor.transform % 2 == 1 then
        width, height = height, width
    end
    width = math.floor(width / monitor.scale + 0.5)
    height = math.floor(height / monitor.scale + 0.5)
    local reserved = monitor.reserved
    local left, top = monitor.x + reserved.left, monitor.y + reserved.top
    local right, bottom = monitor.x + width - reserved.right, monitor.y + height - reserved.bottom
    local limit = math.floor(math.min((right - left) / 16, (bottom - top) / 9))
    local step = math.max(1, math.floor(math.min(width / 16, height / 9) * 0.03 + 0.5))
    local size, at = window.size, window.at
    local units = math.floor(size.x / 16 + 0.5) + direction * step
    units = math.min(limit, math.max(20, units)) -- 320 × 180 minimum
    local w, h = units * 16, units * 9
    local x = anchor_axis(at.x, size.x, w, left, right)
    local y = anchor_axis(at.y, size.y, h, top, bottom)
    hl.dispatch(hl.dsp.window.resize({ window = window, x = w, y = h, relative = false }))
    hl.dispatch(hl.dsp.window.move({ window = window, x = x, y = y, relative = false }))
end

local function resize_by(x, y)
    local normal = hl.dsp.window.resize({ x = x, y = y, relative = true })
    return function()
        local window = hl.get_active_window()
        if window and window.floating and window.monitor then
            for _, tag in ipairs(window.tags) do
                if tag == "triton-pip*" then -- Hyprland marks rule-assigned tags with *
                    return resize_pip(window, x + y > 0 and 1 or -1)
                end
            end
        end
        hl.dispatch(normal)
    end
end

local function bind_resize_keys(prefix, options)
    hl.bind(prefix .. "Left", resize_by(-40, 0), options)
    hl.bind(prefix .. "Right", resize_by(40, 0), options)
    hl.bind(prefix .. "Up", resize_by(0, -40), options)
    hl.bind(prefix .. "Down", resize_by(0, 40), options)
end

hl.bind("ALT + F8", hl.dsp.submap("resize"))
hl.define_submap("resize", function()
    bind_resize_keys("", {})
    bind_window_mode_exits()
end)

-- Workspace navigation and moving windows between workspaces.
for i = 1, 10 do
    local key = i % 10
    hl.bind(main_mod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(main_mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = true }))
end

hl.bind(main_mod .. " + Page_Up", hl.dsp.focus({ workspace = "m+1" }))
hl.bind(main_mod .. " + Page_Down", hl.dsp.focus({ workspace = "m-1" }))
hl.bind(main_mod .. " + KP_Prior", hl.dsp.focus({ workspace = "m-1" }))
hl.bind(main_mod .. " + KP_Next", hl.dsp.focus({ workspace = "m+1" }))
hl.bind(main_mod .. " + ALT + Left", hl.dsp.focus({ workspace = "m-1" }))
hl.bind(main_mod .. " + ALT + Right", hl.dsp.focus({ workspace = "m+1" }))
hl.bind("CTRL + ALT + Left", hl.dsp.focus({ workspace = "m-1" }))
hl.bind("CTRL + ALT + Right", hl.dsp.focus({ workspace = "m+1" }))
hl.bind("CTRL + ALT + Up", hl.dsp.focus({ workspace = "m-1" }))
hl.bind("CTRL + ALT + Down", hl.dsp.focus({ workspace = "m+1" }))
hl.bind(main_mod .. " + Home", hl.dsp.focus({ workspace = 1 }))
hl.bind(main_mod .. " + End", hl.dsp.focus({ workspace = 5 }))

hl.bind(main_mod .. " + SHIFT + Page_Up", hl.dsp.window.move({ workspace = "e-1", follow = true }))
hl.bind(main_mod .. " + SHIFT + Page_Down", hl.dsp.window.move({ workspace = "e+1", follow = true }))
hl.bind(main_mod .. " + SHIFT + KP_Prior", hl.dsp.window.move({ workspace = "e-1", follow = true }))
hl.bind(main_mod .. " + SHIFT + KP_Next", hl.dsp.window.move({ workspace = "e+1", follow = true }))
hl.bind(main_mod .. " + SHIFT + ALT + Left", hl.dsp.window.move({ workspace = "e-1", follow = true }))
hl.bind(main_mod .. " + SHIFT + ALT + Right", hl.dsp.window.move({ workspace = "e+1", follow = true }))
hl.bind("CTRL + SHIFT + ALT + Left", hl.dsp.window.move({ workspace = "e-1", follow = true }))
hl.bind("CTRL + SHIFT + ALT + Right", hl.dsp.window.move({ workspace = "e+1", follow = true }))
hl.bind("CTRL + SHIFT + ALT + Up", hl.dsp.window.move({ workspace = "e-1", follow = true }))
hl.bind("CTRL + SHIFT + ALT + Down", hl.dsp.window.move({ workspace = "e+1", follow = true }))
hl.bind(main_mod .. " + SHIFT + End", hl.dsp.window.move({ workspace = "previous", follow = true }))

-- Resize, focus, and move windows directionally.
bind_resize_keys(main_mod .. " + CTRL + ", { repeating = true })

hl.bind(main_mod .. " + SHIFT + Left", hl.dsp.window.move({ monitor = "left", follow = true }))
hl.bind(main_mod .. " + SHIFT + Right", hl.dsp.window.move({ monitor = "right", follow = true }))
hl.bind(main_mod .. " + SHIFT + Up", hl.dsp.focus({ direction = "up" }))
hl.bind(main_mod .. " + SHIFT + Down", hl.dsp.focus({ direction = "down" }))
hl.bind(main_mod .. " + CTRL + SHIFT + Left", hl.dsp.window.move({ direction = "left" }))
hl.bind(main_mod .. " + CTRL + SHIFT + Right", hl.dsp.window.move({ direction = "right" }))
hl.bind(main_mod .. " + CTRL + SHIFT + Up", hl.dsp.window.move({ direction = "up" }))
hl.bind(main_mod .. " + CTRL + SHIFT + Down", hl.dsp.window.move({ direction = "down" }))

-- Clipboard, shell panels, power, input, screenshots, and utilities.
hl.bind(shortcuts.get("clipboard"), hl.dsp.exec_cmd(clipboard_menu))
hl.bind(main_mod .. " + T", hl.dsp.exec_cmd("~/.local/bin/triton-dictationctl toggle"), { release = true })
hl.bind("F10", hl.dsp.exec_cmd("~/.local/bin/triton-dictationctl toggle"), { release = true })
hl.bind("F7", hl.dsp.exec_cmd("~/.config/hypr/scripts/ttsctl speak-clipboard"), { release = true })
hl.bind(shortcuts.get("quick_settings"), hl.dsp.exec_cmd("qs ipc call quicksettings toggle"))
hl.bind(main_mod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/displayctl dpms toggle"), { locked = true })
hl.bind(main_mod .. " + S", hl.dsp.exec_cmd(power_menu))

hl.bind(main_mod .. " + L", hl.dsp.exec_cmd(power_menu .. " lock"))
hl.bind(main_mod .. " + SHIFT + L", hl.dsp.exec_cmd(power_menu .. " shutdown"))
hl.bind(main_mod .. " + SHIFT + P", hl.dsp.exec_cmd(power_menu .. " reboot"))
hl.bind("CTRL + ALT + Delete", hl.dsp.exec_cmd(power_menu .. " logout"))

hl.bind(shortcuts.get("input_language"), hl.dsp.exec_cmd("~/.config/hypr/scripts/input-toggle.sh"))
hl.bind("F9", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh full"), { locked = true })
hl.bind("SHIFT + F9", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh freeze-area"))
hl.bind("ALT + F9", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh window 0.15"))
hl.bind("Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh full"), { locked = true })
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh freeze-area"))
hl.bind("ALT + Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh window 0.15"))
hl.bind(main_mod .. " + P", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(main_mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind("F11", hl.dsp.window.fullscreen({ mode = "fullscreen" }))

-- Hardware media keys.
hl.bind("F6", hl.dsp.exec_cmd(tts_or_media_toggle .. " F6"), { locked = true })
hl.bind("F8", hl.dsp.exec_cmd(tts_or_media_toggle .. " F8"), { locked = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("~/.config/hypr/scripts/vol-up.sh"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("~/.config/hypr/scripts/vol-down.sh"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("~/.config/hypr/scripts/brightness-up.sh"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("~/.config/hypr/scripts/brightness-down.sh"), { locked = true, repeating = true })
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("~/.config/hypr/scripts/powerctl button"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(tts_or_media_toggle .. " XF86AudioPause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd(tts_or_media_toggle .. " XF86AudioPlay"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Mouse window management and workspace scrolling.
hl.bind(main_mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(main_mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(main_mod .. " + mouse_up", function() workspaces.scroll(1) end)
hl.bind(main_mod .. " + mouse_down", function() workspaces.scroll(-1) end)
