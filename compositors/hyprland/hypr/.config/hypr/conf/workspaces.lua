-- Workspace rules.

hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })

local workspaces = {}
local slots_by_output = {}
local primary_output

function workspaces.set_scroll_slots(primary, slots)
    primary_output = primary
    slots_by_output = slots
end

function workspaces.scroll(direction)
    local monitor = hl.get_active_monitor()
    local active = monitor and monitor.active_workspace
    if not active then
        return
    end

    local slots = slots_by_output[monitor.name]
    if not slots then
        -- During startup or on a machine with manual workspace rules, keep
        -- navigation local until displayctl supplies the numbered slots.
        hl.dispatch(hl.dsp.focus({ workspace = direction > 0 and "m+1" or "m-1" }))
        return
    end

    local occupied = {}
    for _, workspace in ipairs(hl.get_workspaces()) do
        if workspace.id and workspace.windows > 0 and workspace.monitor and workspace.monitor.name == monitor.name then
            occupied[workspace.id] = true
        end
    end

    local last = monitor.name == primary_output and 5 or 1
    local target
    for index, slot in ipairs(slots) do
        if occupied[slot] then
            last = math.max(last, index)
        end
    end
    for index = 1, math.min(last + 1, #slots) do
        local slot = slots[index]
        if direction > 0 and (not active.id or slot > active.id) then
            target = slot
            break
        elseif direction < 0 and (not active.id or slot < active.id) then
            target = slot
        end
    end

    if target then
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end

return workspaces
