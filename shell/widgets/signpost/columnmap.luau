--!strict
-- The column map: where the focused column sits among a niri workspace's columns. Pure; tested
-- by tests/columnmap.test.luau. overlays.luau shows it briefly when that position changes.
-- With Visible Containers on (ctx.data.visibleContainers = N > 0), it also marks the run of N
-- columns that fits on screen. OmniWM doesn't tell widgets where the viewport is, so the run is
-- followed the way niri scrolls without centering: it moves only as far as needed to keep the
-- focused column in it.

local columnmap = {}

export type Model = {
    key: string, -- changes when the workspace, the focused column or the column count does
    count: number,
    focused: number, -- 0 when the focused window isn't in a column (floating)
    tabs: { number }, -- windows per column
    first: number?, -- the columns on screen, first..last; nil when Visible Containers is off
    last: number?,  -- or every column fits
}

-- Nil for dwindle, and for fewer than two columns (nothing to place). `visible` is the Visible
-- Containers setting (nil or 0: off); `start` the run's first column last time, if any.
function columnmap.model(nav: any?, visible: number?, start: number?): Model?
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
    local key = tostring(nav.workspace) .. ":" .. focused .. "/" .. count
    local n = math.floor(tonumber(visible) or 0)
    if n <= 0 or n >= count then
        return { key = key, count = count, focused = focused, tabs = tabs }
    end
    local first = start or (if focused > 0 then focused - n + 1 else 1)
    if focused > 0 then
        if focused < first then first = focused end
        if focused > first + n - 1 then first = focused - n + 1 end
    end
    first = math.clamp(first, 1, count - n + 1)
    local last = first + n - 1
    return { key = key .. "@" .. first .. "-" .. last, count = count, focused = focused, tabs = tabs,
        first = first, last = last }
end

-- Whether a column is in the on-screen run (always false with Visible Containers off).
function columnmap.inView(m: Model, column: number): boolean
    return m.first ~= nil and m.last ~= nil and column >= m.first and column <= m.last
end

-- Segment widths: the focused column long, the rest short, so it reads like a scroll position;
-- the other on-screen columns in between.
function columnmap.width(m: Model, column: number): number
    if column == m.focused then return 26 end
    return if columnmap.inView(m, column) then 16 else 10
end

return columnmap
