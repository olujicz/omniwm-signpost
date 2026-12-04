--!nonstrict
-- A frosted surface in two layers: the material (blur, shape, shadow, motion, placement) on an
-- outer stack with no fill, and the tint and content on the element inside it.
-- Why two: with Reduce Transparency on, OmniShell drops the blur and paints the material's own
-- fill instead. A see-through tint on the same element would then leave the surface see-through
-- with no blur behind it; with no fill there, OmniShell paints the opaque theme surface, and the
-- tint inside only adds to it.

local OUTER = { "key", "material", "blurRadius", "saturation", "shadow", "shadowRadius", "shadowOffset",
    "appear", "exit", "align", "dx", "dy" }

-- `build` is the element's constructor (ui.row, ui.column, …); `blur` the style's blur radius,
-- used when `props` set none; `stack` the outer constructor (ui.stack; tests pass their own).
-- Elements without a material are built as they are.
return function(build, props, blur: number?, stack: any?)
    if props.material == nil then return build(props) end
    local outer = { radius = props.radius, decorative = props.decorative }
    for _, k in OUTER do
        outer[k] = props[k]
        props[k] = nil
    end
    outer.blurRadius = outer.blurRadius or blur
    props.key = "body"
    outer[1] = build(props)
    return (stack or ui.stack)(outer)
end
