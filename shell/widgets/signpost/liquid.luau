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
-- w, h, radius: the surface; look: { fill, shadow, blur }; build and props: the content's
-- constructor and props; `k`: the ui constructors (tests pass their own).

local MARGIN = 24

return function(outer, w: number, h: number, radius: number, look, build, props, k: any?)
    local u = k or ui
    outer.w, outer.h = w, h
    outer[#outer + 1] = u.box{ key = "solidify", w = w, h = h, radius = radius, align = "topLeading",
        material = "regular", blurRadius = 0, saturation = 1, decorative = true }
    outer[#outer + 1] = u.glass{ key = "glass", w = w + 2 * MARGIN, h = h + 2 * MARGIN, dx = -MARGIN, dy = -MARGIN,
        align = "topLeading", fill = look.fill, blurRadius = look.blur, shadow = look.shadow, shadowRadius = 16,
        shadowOffset = { x = 0, y = 4 },
        u.shape{ key = "shape", w = w, h = h, radius = radius, align = "topLeading", dx = MARGIN, dy = MARGIN, hit = false } }
    -- Same size as the stack, so its own `align` (often its children's alignment) can't move it.
    props.w, props.h = w, h
    props.key = props.key or "content"
    outer[#outer + 1] = build(props)
    return u.stack(outer)
end
