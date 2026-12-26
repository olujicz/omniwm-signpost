--!nonstrict
-- A Liquid Glass surface of known size: OmniShell's native glass body (ui.glass: backdrop blur,
-- tint, light rim and shadow) behind the content. Only for pieces whose size is fixed or can be
-- worked out (column map, sheet): a glass body needs its shape's size up front.
--
-- Layers, back to front:
--   solidify  a material with no blur and neutral saturation: invisible, until Reduce
--             Transparency is on; then OmniShell paints it as the opaque theme surface (native
--             glass doesn't follow that setting, so this keeps the surface readable)
--   glass     the body, MARGIN points larger on every side so its shadow and rim have room
--   content   the piece itself, w × h
--
-- `outer`: the placing stack's props (key, align, dx, dy, appear, exit, onClick, decorative…);
-- w, h, radius: the surface; look: { fill, shadow, blur, saturation?, rim?, light?, shadowRadius?,
-- shadowOffset?, cover?, edge?, sheen?, hairline?, margin? }; hairline: one pixel's width; margin: the room around the body for its shadow
-- (MARGIN when not given; a big, soft shadow needs more); build and props: the content's
-- constructor and props; `u`: the ui constructors (tests pass their own).

local MARGIN = 24
local HAIRLINE = 0.5 -- when the look has none: colors.HAIRLINE (tests load this file without colors)

return function(outer, w: number, h: number, radius: number, look, build, props, u)
    local margin = look.margin or MARGIN
    local hairline = look.hairline or HAIRLINE
    -- Under a cover the glass shape sits a hairline in, with a concentric radius. The glass's
    -- corners are circular arcs and the cover's are continuous (squircle) ones, which run inside
    -- a circle of the same radius near where the edges straighten: at full size the glass and its
    -- bright rim peek out past the cover there, a second edge on every corner. A hairline in, the
    -- circle stays inside the cover (checked for radii 8–30) and the cover's edge hides the seam.
    local inset = if look.cover then hairline else 0
    outer.w, outer.h = w, h
    outer[#outer + 1] = u.box{ key = "solidify", w = w, h = h, radius = radius, align = "topLeading",
        material = "regular", blurRadius = 0, saturation = 1, decorative = true }
    outer[#outer + 1] = u.glass{ key = "glass", w = w + 2 * margin, h = h + 2 * margin, dx = -margin, dy = -margin,
        align = "topLeading", fill = look.fill, blurRadius = look.blur, saturation = look.saturation,
        rim = look.rim, light = look.light, blend = 0,
        shadow = look.shadow, shadowRadius = look.shadowRadius or 16, shadowOffset = look.shadowOffset or { x = 0, y = 4 },
        u.shape{ key = "shape", w = w - 2 * inset, h = h - 2 * inset, radius = math.max(0, radius - inset),
            align = "topLeading", dx = margin + inset, dy = margin + inset, hit = false } }
    -- Same size as the stack, so its own `align` (often its children's alignment) can't move it.
    props.w, props.h = w, h
    props.key = props.key or "content"
    -- A cover paints the tint and a dark hairline over the glass, hiding its own bright rim, like
    -- macOS's tinted glass; `sheen` is a faint light hairline just inside it, all the way round.
    if look.cover then
        props.fill, props.radius = look.cover, radius
        props.border, props.borderWidth = look.edge, if look.edge then hairline else nil
    end
    outer[#outer + 1] = build(props)
    if look.sheen then
        -- Even all round, not a gloss on the top edge: macOS's notifications have none.
        outer[#outer + 1] = u.box{ key = "sheen", w = w - 2 * hairline, h = h - 2 * hairline, dx = hairline, dy = hairline,
            radius = math.max(0, radius - hairline), align = "topLeading",
            border = look.sheen, borderWidth = hairline, decorative = true }
    end
    return u.stack(outer)
end
