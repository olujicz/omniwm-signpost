--!nonstrict
-- What the widget reads from OmniShell's ctx, shared by its layers. Pure: tests pass a plain ctx.

local shared = require("./shared")

local context = {}

-- The globally focused workspace's id (its raw name), to find the bar that holds it.
function context.focusedWorkspace(ctx): string?
    for _, w in ctx.data.workspaces or {} do
        if w.focused then return w.id end
    end
    return nil
end

-- This display's active workspace (its raw name), from the island's navigation snapshot; there
-- even when the display has no workspace bar.
function context.navWorkspace(island): string?
    local nav = island and island.navigation
    return if nav and nav.workspace ~= nil then tostring(nav.workspace) else nil
end

-- The focused workspace's layout ("niri" or "dwindle"): the island's navigation snapshot,
-- else this display's bar.
function context.focusedLayout(ctx): string?
    local island = ctx.data.island
    local nav = island and island.navigation
    if nav and nav.layout then return nav.layout end
    local bar = ctx.data.bar
    return bar and bar.layout
end

-- This display's pixels per point, or nil before OmniWM 0.9.7, which doesn't tell. Selected, so
-- the widget isn't drawn again for the rest of the bar's data.
function context.scale(ctx): number?
    return if ctx.select then ctx.select("bar", "scale") else nil
end

-- The keyboard mode now: the bar reports its kind live (when this display has a native bar);
-- the trigger from setup.luau carries a named mode's name and covers displays without a bar.
function context.currentMode(ctx): string?
    local bar = ctx.data.bar
    local kind = bar and bar.style and bar.style.keyboardMode
    if kind == "named" then return ctx.state.mode or "named" end
    return kind or ctx.state.mode
end

-- The bottom of the area windows use (above the Dock), display-local: from the island's
-- usableRect when it looks right, else the display's height.
function context.usableBottom(island): number
    local r, height = island.usableRect, island.size.h
    if r and r.y + r.h <= height and r.y + r.h > height / 2 then return r.y + r.h end
    return height
end

-- A value the widget keeps in `store` (omniwm.store), read once and then kept in ctx.state
-- (false: none saved); the triggers that change it set both.
function context.saved(ctx, store, name: string): any
    local state = ctx.state
    if state[name] == nil then
        local value = store.get(name)
        state[name] = if value == nil then false else value
    end
    return state[name] or nil
end

-- Whether the island instance on this display is the one a command for `display`
-- (nil: the focused display) is for. See shared.isTarget.
function context.isTarget(ctx, display: string?): boolean
    local island = ctx.data.island
    if not island then return false end
    local bar = ctx.data.bar
    return shared.isTarget(display, island.display, bar and bar.workspaces,
        context.focusedWorkspace(ctx), bar and bar.monitorId, context.navWorkspace(island))
end

return context
