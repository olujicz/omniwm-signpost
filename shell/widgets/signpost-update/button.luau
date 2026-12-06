--!nonstrict
-- The update button (init.luau): its look and its click. Pure; tests pass fake `ui`, `omniwm`.
-- `look` is the shell style's own library (lib/look.luau), so the button looks like the bar's
-- other items in any style; without one it draws a plain accent button.

local button = {}

-- The init.luau command Signpost registers for the update (config/signpost/core.luau).
button.COMMAND = "Signpost: Update"
button.SIZE = 28
button.SYMBOL = "arrow.down.circle"

-- The newer version from the shell var, or nil.
function button.available(vars: any): string?
    local v = vars and vars["signpost.updateAvailable"]
    if type(v) == "string" and string.match(v, "^[0-9]+%.[0-9]+%.[0-9]+$") then return v end
    return nil
end

function button.render(ctx, ui, omniwm, look: any?)
    local version = button.available(ctx.data.vars)
    if not version then
        return ui.box{ key = "none", w = 0, h = 0 }
    end
    local props = {
        key = "update", cursor = "pointer",
        help = "Signpost " .. version .. " is out: click to update",
        onClick = function()
            omniwm.invokeFlexCommand(button.COMMAND)
        end,
    }
    if look and look.bar and look.barGlyph and ctx.data.bar then
        local scale = if look.scale then look.scale(ctx) else 1
        props[1] = look.barGlyph(ctx, { name = button.SYMBOL, size = 14 * scale, weight = "medium", color = "accent" })
        return look.bar(ctx, props)
    end
    props.w, props.h, props.radius, props.center = button.SIZE, button.SIZE, 8, true
    props.fill, props.hover = "accent/0.18", "accent/0.3"
    props[1] = ui.symbol{ key = "symbol", name = button.SYMBOL, size = 15, weight = "semibold", color = "accent" }
    return ui.box(props)
end

return button
