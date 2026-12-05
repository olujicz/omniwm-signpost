--!strict
-- Where the display's pieces sit: the notice and the HUD (when they aren't on a window), the
-- column map and the meeting chip. setup{ positions = … } sends one shell var per piece,
--   signpost.position.<piece> = "<align> <x> <y>"   e.g. "topTrailing 0 0"
-- with an OmniShell align and a nudge in points (x right, y down); unset, the piece keeps its
-- default spot. Window notices keep noticePosition (top or bottom of the window).
-- No ui/omniwm globals: tests/placement.test.luau calls it directly.

local placement = {}

-- The pieces that take a position. The config half (options.luau) keeps its own copy;
-- tests/placement.test.luau checks they match.
placement.PIECES = { "notice", "hud", "columnMap", "meetingChip" }

-- The HUD's default spot, as on older macOS: low in the middle of the display, this far above
-- the Dock (or the bottom edge).
placement.HUD_LIFT = 120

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

return placement
