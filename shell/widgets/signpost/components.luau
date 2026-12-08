--!strict
-- Which island components Signpost shows, and with which views. Pure; tested by
-- tests/components.test.luau.
--
-- Components are packages (shell/widgets/<name>/component.manifest.luau + component.luau) that
-- shell.luau lists under `island.components`. Signpost shows each enabled one in a small strip
-- at the top of the display, split around the notch; clicking one with an "expanded" view opens
-- it below the strip.

local components = {}

export type Mount = { id: string, widget: string, title: string, compact: string, expanded: string?, overlay: string? }

-- Views tried for the strip, best first; else the package's first view.
local COMPACT = { "compact", "bar", "peek" }

local function has(views: { string }, name: string): boolean
    return table.find(views, name) ~= nil
end

-- The enabled, working instances in shell.luau order, with the views to mount.
function components.mounts(infos: { any }?, catalog: { any }?): { Mount }
    local views: { [string]: { string } } = {}
    for _, entry in catalog or {} do
        if type(entry.widget) == "string" and type(entry.views) == "table" and not entry.error then
            views[entry.widget] = entry.views
        end
    end
    local out: { Mount } = {}
    for _, info in infos or {} do
        local declared = views[info.widget]
        if info.enabled == false or info.error or not declared or #declared == 0 then continue end
        local compact = declared[1]
        for _, name in COMPACT do
            if has(declared, name) then
                compact = name
                break
            end
        end
        table.insert(out, {
            id = info.id,
            widget = info.widget,
            title = if type(info.title) == "string" and info.title ~= "" then info.title else info.widget,
            compact = compact,
            expanded = if has(declared, "expanded") and compact ~= "expanded" then "expanded" else nil,
            overlay = if has(declared, "overlay") then "overlay" else nil,
        })
    end
    return out
end

-- Splits the strip around a notch: the first half left of it, the rest right.
function components.split(list: { Mount }, notched: boolean): ({ Mount }, { Mount })
    if not notched then return list, {} end
    local left, right = {}, {}
    local half = math.ceil(#list / 2)
    for i, m in list do
        table.insert(if i <= half then left else right, m)
    end
    return left, right
end

-- Hide until hover: setup{ componentsOnHover = true } sets shell var signpost.components to "hover".
function components.onHover(vars: { [string]: string }?): boolean
    return vars ~= nil and vars["signpost.components"] == "hover"
end

-- Where the pointer reveals hidden components: over the notch, else this wide in the top middle.
components.ZONE_W = 200

function components.zone(width: number, h: number, notch: { x: number, w: number, h: number }?): { x: number, w: number, h: number }
    if notch then return { x = notch.x, w = notch.w, h = h } end
    local w = math.min(components.ZONE_W, width)
    return { x = math.floor((width - w) / 2), w = w, h = h }
end

-- Notes that the pointer entered (`inside`) or left the part `key` (the zone, a strip half, the
-- panel) in `state.hoverIn`; true while it is on any of them.
function components.track(state: { [string]: any }, key: string, inside: boolean): boolean
    local set = state.hoverIn or {}
    set[key] = if inside then true else nil
    state.hoverIn = set
    return next(set) ~= nil
end

-- True while the pointer is on any part (components.track).
function components.inside(state: { [string]: any }): boolean
    return state.hoverIn ~= nil and next(state.hoverIn) ~= nil
end

-- Components designed for the pure-black Dynamic Island panel (instead of a themed glass sheet).
function components.isDarkPanel(widget: string?): boolean
    return widget == "signpost-pomodoro"
end

-- True when a component's activity asks for its full-screen `overlay` view.
function components.wantsOverlay(activity: any): boolean
    if type(activity) ~= "table" or type(activity.views) ~= "table" then return false end
    return table.find(activity.views, "overlay") ~= nil
end

return components
