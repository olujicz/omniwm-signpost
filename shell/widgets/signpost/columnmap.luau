--!strict
-- The column map: where the focused column sits among a niri workspace's columns. Pure; tested
-- by tests/columnmap.test.luau. init.luau shows it briefly when that position changes.

local columnmap = {}

export type Model = {
    key: string, -- changes when the workspace, the focused column or the column count does
    count: number,
    focused: number, -- 0 when the focused window isn't in a column (floating)
    tabs: { number }, -- windows per column
}

-- Nil for dwindle, and for fewer than two columns (nothing to place).
function columnmap.model(nav: any?): Model?
    if not nav or nav.layout ~= "niri" then return nil end
    local tabs: { number } = {}
    local count, focused = 0, 0
    for _, w in nav.windows or {} do
        local c = tonumber(w.column) or 0
        if c > 0 then
            tabs[c] = (tabs[c] or 0) + 1
            count = math.max(count, c)
            if w.id == nav.focused then focused = c end
        end
    end
    if count < 2 then return nil end
    for i = 1, count do
        tabs[i] = tabs[i] or 0
    end
    return { key = tostring(nav.workspace) .. ":" .. focused .. "/" .. count, count = count, focused = focused, tabs = tabs }
end

-- Segment widths: the focused column long, the rest short, so it reads like a scroll position.
function columnmap.width(m: Model, column: number): number
    return if column == m.focused then 26 else 10
end

return columnmap
