-- User-editable shell shortcut overrides written by Triton Settings.
local defaults = {
    launcher = "SUPER + A",
    quick_settings = "SUPER + CTRL + S",
    clipboard = "SUPER + V",
    input_language = "SUPER + SPACE",
}

local function trim(value)
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function validShortcut(value)
    if #value == 0 or #value > 80 or not value:match("^[A-Z0-9_+ %-]+$") then
        return false
    end

    local parts = {}
    for part in value:gmatch("[^+]+") do
        parts[#parts + 1] = trim(part)
    end
    if #parts < 2 then
        return false
    end

    local modifiers = { SUPER = true, CTRL = true, ALT = true, SHIFT = true }
    local seen = {}
    for index = 1, #parts - 1 do
        local modifier = parts[index]
        if not modifiers[modifier] or seen[modifier] then
            return false
        end
        seen[modifier] = true
    end

    return parts[#parts]:match("^[A-Z0-9_]+$") ~= nil
end

local function readOverrides()
    local home = os.getenv("HOME") or ""
    local configHome = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
    local file = io.open(configHome .. "/hypr/triton-keyboard.ini", "r")
    if not file then
        return {}
    end

    local overrides = {}
    local inSection = false
    for line in file:lines() do
        local section = line:match("^%s*%[([^%]]+)%]%s*$")
        if section then
            inSection = section == "KeyboardShortcuts"
        elseif inSection then
            local key, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
            if key and defaults[key] and validShortcut(value) then
                overrides[key] = value
            end
        end
    end
    file:close()
    return overrides
end

local overrides = readOverrides()

return {
    get = function(key)
        return overrides[key] or defaults[key]
    end,
    defaults = defaults,
}
