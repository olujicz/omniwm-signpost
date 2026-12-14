--!nonstrict
-- The update button (init.luau): its look and its click. Pure; tests pass fake `ui`, `omniwm`.
-- `look` is the shell style's own library (lib/look.luau), so the button looks like the bar's
-- other items in any style; without one it draws a plain accent button.

local button = {}

-- The init.luau command Signpost registers for the update (config/signpost/core.luau).
button.COMMAND = "Signpost: Update"
button.SIZE = 28
button.SYMBOL = "arrow.down.circle"

-- The version to update to from the shell var, or nil. The config half publishes it only when
-- an update is due; versions can start over, so any well-formed version other than the
-- installed one (`current`, Signpost's widget version, when known) counts, not only a higher one.
function button.available(vars: any, current: string?): string?
    local v = vars and vars["signpost.updateAvailable"]
    if type(v) ~= "string" or not string.match(v, "^v?[0-9]+%.[0-9]+%.[0-9]+$") then return nil end
    local plain = string.gsub(v, "^v", "")
    if current and plain == string.gsub(current, "^v", "") then return nil end
    return v
end

-- Whether the config half's check found an install that broke off (shell var signpost.install,
-- "broken X"): the update finishes it. With `current` known, only one of that version.
function button.repair(vars: any, current: string?): boolean
    local v = vars and vars["signpost.install"]
    if type(v) ~= "string" then return false end
    local version = string.match(v, "^broken v?([^ ]+)$")
    if not version then return false end
    return current == nil or version == string.gsub(current, "^v", "")
end

-- `current`: the installed version when known (tests); init.luau has none to give.
function button.render(ctx, ui, omniwm, look: any?, current: string?)
    local version = button.available(ctx.data.vars, current)
    local repair = not version and button.repair(ctx.data.vars, current)
    if not version and not repair then
        return ui.box{ key = "none", w = 0, h = 0 }
    end
    local props = {
        key = "update", cursor = "pointer",
        help = if version then "Signpost " .. version .. " is out: click to update"
            else "Signpost's last install broke off: click to finish it",
        onClick = function()
            omniwm.invokeFlexCommand(button.COMMAND)
        end,
    }
    if look and look.bar and look.barGlyph and ctx.data.bar then
        local scale = if look.scale then look.scale(ctx) else 1
        -- The symbol in a square stack of its own, so it sits in the middle whatever container
        -- the style's bar item is (a column on a vertical bar aligns its children to the edge).
        local height = ctx.data.bar.style and ctx.data.bar.style.height
        local side = if type(height) == "number" then math.max(20, height - 8) else button.SIZE
        props.w, props.h, props.pad = side, side, 0
        props[1] = ui.stack{ key = "middle", w = side, h = side, align = "center",
            look.barGlyph(ctx, { name = button.SYMBOL, size = 14 * scale, weight = "medium", color = "accent" }) }
        return look.bar(ctx, props)
    end
    props.w, props.h, props.radius, props.center = button.SIZE, button.SIZE, 8, true
    props.fill, props.hover = "accent/0.18", "accent/0.3"
    props[1] = ui.symbol{ key = "symbol", name = button.SYMBOL, size = 15, weight = "semibold", color = "accent" }
    return ui.box(props)
end

return button
