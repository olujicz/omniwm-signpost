--!strict
-- "Bring it here": puts a window that is somewhere else next to the focused one.
-- Pure: returns the dispatches to run; core.luau runs them. Tested by tests/bring.test.luau.

local bring = {}

export type Dispatch = { string }

-- Window `id`'s row in the event's "windows" read, or nil. notice.luau uses it too.
local function row(e: any, id: string?): any?
    if not id then return nil end
    for _, w in e.windows or {} do
        if w.id == id then return w end
    end
    return nil
end
bring.row = row

-- The workspace you're on: the focused one, else the one OmniWM calls current.
function bring.focusedWorkspace(e: any): any?
    local current = nil
    for _, ws in e.workspaces or {} do
        if ws.focused then return ws end
        if ws.current and not current then current = ws end
    end
    return current
end

-- What to dispatch to bring window `id` to the focused workspace and focus it, or nil and why.
-- With a focused window here, OmniWM summons it to the right of that one (niri and dwindle);
-- on an empty workspace it is moved there.
function bring.plan(e: any, id: string?): ({ Dispatch }?, string?)
    local w = row(e, id)
    if not w or not id then return nil, "gone" end
    if w.scratchpad then return nil, "scratchpad" end
    -- A minimized window or one of a hidden app is left alone.
    if w.minimized or w.appHidden then return nil, "hidden" end
    local ws = bring.focusedWorkspace(e)
    if not ws then return nil, "no workspace" end
    if w.workspace == ws.name then return { { "window", "focus", id } }, nil end
    local anchor = row(e, e.windowId)
    if anchor and anchor.id ~= id and anchor.workspace == ws.name then
        return { { "window", "summon-right", id }, { "window", "focus", id } }, nil
    end
    return { { "window", "move-to-workspace", id, ws.name }, { "window", "focus", id } }, nil
end

-- The notice text for a plan that came back nil: `reason` from bring.plan, `id` the window asked for.
function bring.why(reason: string?, id: string?): string
    if reason == "scratchpad" then return "it's in a scratchpad" end
    if reason == "no workspace" then return "no focused workspace" end
    if reason == "hidden" then return "it's minimized or its app is hidden" end
    if id then return "that window has closed" end
    return "no window opened elsewhere"
end

return bring
