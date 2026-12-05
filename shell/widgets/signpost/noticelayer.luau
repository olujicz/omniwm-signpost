--!nonstrict
-- Notices: the `show` and `hide` triggers, and the layer that draws the current one. A notice
-- with a window (windowX/Y/W/H) sits at the bottom of that window (top with shell var
-- signpost.noticePosition = "top"), else at the top of the display.
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.

local message = require("./message")
local looks = require("./looks")
local context = require("./context")

local DEFAULT_SYMBOL = "bell.fill"
local WINDOW_INSET = 28 -- gap between a window notice and the window's edge (top or bottom)

return function(deps)
    local ui, omniwm, json = deps.ui, deps.omniwm, deps.json
    local DECORATIVE = looks.decorative(ui)
    local layer = {}

    function layer.hide(ctx)
        local state = ctx.state
        if state.timer then
            state.timer:cancel()
            state.timer = nil
        end
        state.notice = nil
    end

    -- The look notices take when they name none: the saved one, else the style's.
    function layer.savedLook(ctx, C): string
        local look = context.saved(ctx, omniwm.store, "look")
        if type(look) == "string" and message.isLook(look) then return look end
        return C.style.defaultLook
    end

    function layer.show(ctx, raw: string)
        local notice, err = message.parse(raw, json.decode)
        if not notice then
            omniwm.log("signpost: " .. tostring(err))
            return
        end
        if not context.isTarget(ctx, message, notice.display) then return end
        local state = ctx.state
        layer.hide(ctx)
        state.seq = (state.seq or 0) + 1
        local seq = state.seq
        local timer, timerErr = omniwm.after(notice.seconds, function()
            if state.seq == seq then
                state.timer = nil
                state.notice = nil
            end
        end)
        -- No timer, no way to take the notice down: skip it rather than leave it up.
        if not timer then
            omniwm.log("signpost: notice timer: " .. tostring(timerErr))
            return
        end
        state.timer = timer
        state.notice = notice
    end

    -- The current notice in colors `C`; `chipH`: the meeting chip's height when this display
    -- shows it, so a notice at the top goes under it.
    function layer.render(ctx, island, C, chipH: number?)
        local width, height = island.size.w, island.size.h
        local notice = ctx.state.notice
        if not notice then return nil end
        local m = {
            title = notice.title, text = notice.text, detail = notice.detail, bundle = notice.bundle,
            symbol = notice.symbol or DEFAULT_SYMBOL,
            -- A named accent follows the theme's system color (lighter or darker with the mode).
            accent = notice.accentName and C.accents and C.accents[notice.accentName] or notice.accent,
            measure = ctx.format and ctx.format.measure,
        }
        local look = notice.look or layer.savedLook(ctx, C)
        -- At the window: bottom centre (or top centre, see noticePosition), inside the part of the
        -- window on this display, between the menu bar and the Dock; at the top of the display
        -- when the card wouldn't fit there (window mostly off-screen, too short or too narrow).
        local place = notice.window and message.windowPlacement(notice.window, width,
            message.usableBottom(island.usableRect, height), (island.menuBar or 0) + 8,
            looks.height(look, C, m), WINDOW_INSET, looks.WIDTH[look])
        local ok, build, props = pcall(looks.build, look, m, { ui = if place then DECORATIVE else ui, raw = ui, C = C })
        if not ok then
            omniwm.log("signpost: notice look " .. look .. ": " .. tostring(build))
            return nil
        end
        -- A new key per notice, so a repeat of the same notice animates in again.
        props.key = props.key .. ctx.state.seq
        if place then
            -- Decorative: clicks go to the window under the notice. A child's own `align` places it
            -- in its parent (as in focus-ribbon).
            local atTop = (ctx.data.vars or {})["signpost.noticePosition"] == "top"
            props.align = if atTop then "top" else "bottom"
            props.dy = if atTop then WINDOW_INSET else -WINDOW_INSET
            props.decorative = true
            -- The looks slide in from above; at the bottom of a window they rise from below.
            if not atTop then message.mirrorMotion(props) end
            return ui.stack{ key = "notice", w = width, h = height, align = "topLeading",
                ui.stack{ key = "window", w = place.w, h = place.h, dx = place.x, dy = place.y, align = "topLeading",
                    build(props) } }
        end
        props.onClick = function(next) layer.hide(next) end
        props.align = "top"
        props.dy = message.noticeTop(island.menuBar, chipH)
        return ui.stack{ key = "notice", w = width, h = height, align = "top", build(props) }
    end

    return layer
end
