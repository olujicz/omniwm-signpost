--!strict
-- Where the display's pieces sit: the notice (when it isn't on a window) and the
-- column map. setup{ positions = … } sends one shell var per piece,
--   signpost.position.<piece> = "<align> <x> <y>"   e.g. "topTrailing 0 0"
-- with an OmniShell align and a nudge in points (x right, y down); unset, the piece keeps its
-- default spot. Window notices go by setup{ positions = { window = … } } (top or bottom of the window).
-- No ui/omniwm globals: tests/placement.test.luau calls it directly.

local placement = {}

-- The pieces that take a position. The config half (options.luau) keeps its own copy;
-- tests/placement.test.luau checks they match.
placement.PIECES = { "notice", "columnMap" }

-- Gap between a piece and the side of the display, at the left or right: as macOS insets its
-- own notifications.
placement.SIDE = 16

local ALIGNS = {
    top = true, bottom = true, center = true, leading = true, trailing = true,
    topLeading = true, topTrailing = true, bottomLeading = true, bottomTrailing = true,
}

export type Position = { align: string, x: number, y: number }

-- The position of `piece` from the shell vars, else `default` with no nudge.
function placement.read(vars: { [string]: string }?, piece: string, default: string): Position
    local v = vars and vars["signpost.position." .. piece]
    if type(v) == "string" then
        local a, x, y = string.match(v, "^([A-Za-z]+)[ ]+([-0-9.]+)[ ]+([-0-9.]+)$")
        local nx, ny = tonumber(x), tonumber(y)
        if a and ALIGNS[a] and nx and ny then return { align = a, x = nx, y = ny } end
    end
    return { align = default, x = 0, y = 0 }
end

-- The edge an align sits on: "top", "bottom" or nil (the middle row).
function placement.edge(align: string): string?
    if string.sub(align, 1, 3) == "top" then return "top" end
    if string.sub(align, 1, 6) == "bottom" then return "bottom" end
    return nil
end

-- The side an align sits on: "leading", "trailing" or nil (the middle column).
function placement.side(align: string): string?
    if string.find(align, "eading", 1, true) then return "leading" end
    if string.find(align, "railing", 1, true) then return "trailing" end
    return nil
end

-- The offset (dx, dy) of a piece placed with `pos` in a display-sized stack: `top` and `bottom`
-- are its gaps from those edges (the menu bar and the Dock already counted), SIDE from the sides,
-- then the nudge.
function placement.offset(pos: Position, top: number, bottom: number): (number, number)
    local edge, side = placement.edge(pos.align), placement.side(pos.align)
    local dy = if edge == "top" then top elseif edge == "bottom" then -bottom else 0
    local dx = if side == "leading" then placement.SIDE elseif side == "trailing" then -placement.SIDE else 0
    return dx + pos.x, dy + pos.y
end

-- The pieces slide in from their own edge: `from` is the edge their motion was made for.
-- True when `pos` puts the piece on the other one, so its motion should be mirrored.
function placement.flips(pos: Position, from: string): boolean
    local edge = placement.edge(pos.align)
    if from == "top" then return edge == "bottom" end
    return edge == "top"
end

-- Where a window notice goes: the part of the window on this display (local top-left points),
-- between `top` (below the menu bar) and `bottom` (above the Dock), so a card at the rect's top
-- or bottom edge clears both. Nil when a `cardH`-tall card plus `inset` wouldn't fit, or the
-- slice is less than half as wide as the card (`cardW`, looks.width); the caller then shows it at the
-- top of the display. A slice narrower than the card widens around its centre, kept on the
-- display, so the card is never cut off at the display's edge.
function placement.windowPlacement(win: { x: number, y: number, w: number, h: number }, width: number,
    bottom: number, top: number, cardH: number, inset: number, cardW: number?): { x: number, y: number, w: number, h: number }?
    local x = math.max(win.x, 0)
    local y = math.max(win.y, top)
    local right = math.min(win.x + win.w, width)
    local low = math.min(win.y + win.h, bottom)
    local w = right - x
    if w < 1 or low - y < cardH + inset then return nil end
    if cardW and w < cardW then
        if w < cardW / 2 then return nil end
        local centre = x + w / 2
        w = math.min(cardW, width)
        x = math.clamp(centre - w / 2, 0, width - w)
    end
    return { x = x, y = y, w = w, h = low - y }
end

-- The bottom of the area windows use (above the Dock), display-local: from the island's
-- usableRect when it looks right, else the display's height.
function placement.usableBottom(r: { y: number, h: number }?, height: number): number
    if r and r.y + r.h <= height and r.y + r.h > height / 2 then return r.y + r.h end
    return height
end

-- Where a notice (or the column map) at the top of the display goes: under the menu bar.
function placement.noticeTop(menuBar: number?): number
    return (menuBar or 0) + 8
end

-- A notice's appear and exit motion mirrored top to bottom, for a card at the bottom of a
-- window: the looks slide in from above. Changes `props` in place.
function placement.mirrorMotion(props: { [string]: any })
    for _, name in { "appear", "exit" } do
        local m = props[name]
        if type(m) == "table" and type(m.dy) == "number" then
            local copy = table.clone(m)
            copy.dy = -m.dy
            props[name] = copy
        end
    end
end

-- How far above the usable bottom (the Dock) a piece at the bottom of the display sits.
placement.BOTTOM_GAP = 18

-- Where `piece` sits on the display: its position (shell var signpost.position.<piece>, else
-- `default`) and its offset, under the menu bar at the top and above the Dock at the bottom.
function placement.place(island: any, vars: { [string]: string }?, piece: string, default: string): (Position, number, number)
    local height = island.size.h
    local pos = placement.read(vars, piece, default)
    local bottom = height - placement.usableBottom(island.usableRect, height) + placement.BOTTOM_GAP
    local dx, dy = placement.offset(pos, placement.noticeTop(island.menuBar), bottom)
    return pos, dx, dy
end

return placement
