--!nonstrict
-- A Liquid Glass surface of known size: OmniShell's native glass body (ui.glass: backdrop blur,
-- tint, light rim and shadow) behind the content. Only for pieces whose size is fixed or can be
-- worked out (column map, meeting chip, HUD notice): a glass body needs its shape's size up front.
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
-- shadowOffset?, cover?, edge?, edgeWidth?, sheen?, veil? }; build and props: the content's
-- constructor and props; `k`: the ui constructors (tests pass their own).

local MARGIN = 24
local HAIRLINE = 0.5 -- colors.HAIRLINE (tests load this file without colors)

return function(outer, w: number, h: number, radius: number, look, build, props, k: any?)
    local u = k or ui
    outer.w, outer.h = w, h
    outer[#outer + 1] = u.box{ key = "solidify", w = w, h = h, radius = radius, align = "topLeading",
        material = "regular", blurRadius = 0, saturation = 1, decorative = true }
    outer[#outer + 1] = u.glass{ key = "glass", w = w + 2 * MARGIN, h = h + 2 * MARGIN, dx = -MARGIN, dy = -MARGIN,
        align = "topLeading", fill = look.fill, blurRadius = look.blur, saturation = look.saturation,
        rim = look.rim, light = look.light, gradient = look.gradient, blend = 0,
        shadow = look.shadow, shadowRadius = look.shadowRadius or 16, shadowOffset = look.shadowOffset or { x = 0, y = 4 },
        u.shape{ key = "shape", w = w, h = h, radius = radius, align = "topLeading", dx = MARGIN, dy = MARGIN, hit = false } }
    -- Same size as the stack, so its own `align` (often its children's alignment) can't move it.
    props.w, props.h = w, h
    props.key = props.key or "content"
    -- A cover paints the tint and a dark hairline over the glass, hiding its own bright rim, like
    -- macOS's tinted glass; `sheen` is a faint light hairline just inside it, all the way round.
    if look.cover then
        props.fill, props.radius = look.cover, radius
        props.border, props.borderWidth = look.edge, if look.edge then look.edgeWidth or HAIRLINE else nil
    end
    outer[#outer + 1] = build(props)
    -- A veil washes the whole piece with a faint light color (dark mode), over the content so the
    -- content's own cover can't hide it; decorative, so clicks still reach the content.
    if look.veil and look.veil ~= "#00000000" then
        outer[#outer + 1] = u.box{ key = "veil", w = w, h = h, radius = radius, align = "topLeading",
            fill = look.veil, decorative = true }
    end
    if look.sheen then
        -- Even all round, not a gloss on the top edge: macOS's notifications have none.
        local inset = look.edgeWidth or HAIRLINE
        outer[#outer + 1] = u.box{ key = "sheen", w = w - 2 * inset, h = h - 2 * inset, dx = inset, dy = inset,
            radius = math.max(0, radius - inset), align = "topLeading",
            border = look.sheen, borderWidth = HAIRLINE, decorative = true }
    end
    return u.stack(outer)
end
