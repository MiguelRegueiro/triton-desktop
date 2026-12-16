-- Machine-local settings live outside Stow and never change the shared layout.
local state_dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr-local"
hl.on("config.reloaded", function()
    hl.exec_cmd("~/.config/hypr/scripts/displayctl restore-bit-depths")
end)

local local_path = state_dir .. "/monitors.lua"
local local_file = io.open(local_path, "r")
if local_file then
    local_file:close()
    dofile(local_path)
    return
end

-- Generic first-run baseline: ask connected outputs for their preferred mode
-- and let Hyprland arrange them. The Display settings page saves per-machine
-- resolutions, scales, transforms, and positions outside the shared config.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

local monitors = hl.get_monitors({ all = true })
if #monitors > 0 then
    hl.on("config.reloaded", function()
        hl.exec_cmd("~/.config/hypr/scripts/displayctl route-workspaces")
    end)
end

local profile = io.open(state_dir .. "/displays.json", "r")
if not profile then
    return
end
profile:close()

-- Display Settings applies explicit rules at runtime. Carry them through a
-- config reload so the first-run fallback cannot move or modeset live outputs.
local mirror_sources = {}
for _, monitor in ipairs(monitors) do
    for _, mirror in ipairs(monitor.mirrors) do
        mirror_sources[mirror.name] = monitor.name
    end
end
for _, monitor in ipairs(monitors) do
    if monitor.enabled then
        hl.monitor({
            output = monitor.name,
            mode = ("%dx%d@%.3f"):format(monitor.size.width, monitor.size.height, monitor.refresh_rate),
            position = ("%dx%d"):format(monitor.x, monitor.y),
            scale = monitor.scale,
            transform = monitor.transform,
            mirror = mirror_sources[monitor.name] or "",
        })
    end
end
