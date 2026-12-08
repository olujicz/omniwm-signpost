--!nonstrict
-- Alerts: the `alert` trigger and the layer that draws the current one, a large card in the
-- middle of the display over a light dim, for what must not be missed (a meeting about to
-- start). Unlike a notice it has no timer of its own: it stays until its button or Dismiss is
-- clicked, `alert off` comes, or its `until` time passes. alert.luau checks the JSON.
-- Without `display` it shows on every display; answering it on one takes it off all of them.
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.

local alert = require("./alert")
local colors = require("./colors")
local liquid = require("./liquid")

local WIDTH = 520
local PAD = 28
local RADIUS = 30
local MARK = 56 -- the symbol's disc
local GAP = 20
local TITLE = 30 -- title size; its line is about 1.2 times that
local BUTTON_H = 48
local TICK = 10 -- seconds between countdown updates while an alert shows
local OFF = "shell trigger signpost alert off"

return function(deps)
    local ui, omniwm, json = deps.ui, deps.omniwm, deps.json
    local layer = {}

    local function stopTicker(state)
        if state.alertTimer then
            state.alertTimer:cancel()
            state.alertTimer = nil
        end
    end

    function layer.hide(ctx)
        stopTicker(ctx.state)
        ctx.state.alert = nil
    end

    -- Re-renders every TICK seconds while the alert shows, so its countdown moves and it goes
    -- once its time is up.
    local function tick(state)
        stopTicker(state)
        local timer = omniwm.after(TICK, function()
            state.alertTimer = nil
            if state.alert then
                state.alertTick = (state.alertTick or 0) + 1
                tick(state)
            end
        end)
        state.alertTimer = timer
    end

    -- Whether the alert for this display.
    local function here(ctx, a): boolean
        local island = ctx.data.island
        return not a.display or (island ~= nil and a.display == island.display)
            or a.display == (ctx.data.bar and ctx.data.bar.monitorId)
    end

    function layer.trigger(ctx, value: string?)
        local raw = value or ""
        if raw == "off" or raw == "" then
            layer.hide(ctx)
            return
        end
        local a, err = alert.parse(raw, json.decode)
        if not a then
            omniwm.log("signpost: alert: " .. tostring(err))
            return
        end
        -- One for another display (or one that isn't there): nothing to keep, or to tick for.
        if not here(ctx, a) then
            layer.hide(ctx)
            return
        end
        local state = ctx.state
        state.alertSeq = (state.alertSeq or 0) + 1
        state.alert = a
        tick(state)
    end

    -- Takes the alert off this display at once, and off the others through the trigger.
    local function answer(next, command: (() -> ())?)
        if command then command() end
        layer.hide(next)
        omniwm.run(OFF)
    end

    -- Escape answers the alert as Dismiss does. True when there was one here to dismiss, so the
    -- sheet under it (sheetlayer.luau) leaves the key alone: the alert comes first.
    function layer.escape(ctx): boolean
        local a = ctx.state.alert
        if not a or alert.expired(a, ctx.data.seconds) or not here(ctx, a) then return false end
        answer(ctx)
        return true
    end

    local function onKey(next, e)
        if e and e.key == "escape" then layer.escape(next) end
    end

    local function titleLines(ctx, title: string, inner: number): number
        local measure = ctx.format and ctx.format.measure
        if not measure then return if #title > 28 then 2 else 1 end
        local w = measure(title, { size = TITLE, weight = "bold" })
        return if type(w) == "number" and w > inner then 2 else 1
    end

    -- `hover`: a fill for the pointer on it (OmniShell's hover replaces the fill); without one the
    -- button fades a little instead, so an accent button keeps its color.
    local function button(key: string, label: string, symbol: string?, fill: string, color: string, hover: string?, onClick)
        local row = { key = key, h = BUTTON_H, gap = 8, radius = BUTTON_H / 2, fill = fill, cursor = "pointer",
            hover = hover, hoverOpacity = if hover then nil else 0.88, pressScale = 0.96, pressAnimate = { response = 0.25, bounce = 0.3 }, onClick = onClick,
            ui.box{ key = "lead", w = 14, h = 1, decorative = true } }
        if symbol then
            row[#row + 1] = ui.symbol{ key = "symbol", name = symbol, size = 17, weight = "semibold", color = color }
        end
        -- 256: Dismiss (~110), two gaps and this button's symbol and padding still fit the 464 inside.
        row[#row + 1] = ui.text{ key = "label", text = label, size = 18, weight = "semibold", color = color, lines = 1,
            maxWidth = 256 }
        row[#row + 1] = ui.box{ key = "trail", w = 14, h = 1, decorative = true }
        return ui.row(row)
    end

    -- The current alert in colors `C`, or nil.
    function layer.render(ctx, island, C)
        local a = ctx.state.alert
        if not a then return nil end
        local now = ctx.data.seconds
        if alert.expired(a, now) then
            layer.hide(ctx)
            return nil
        end
        -- Its display went away (or was renumbered) since it came: take it down, or its ticker
        -- would run and Escape would go to it for good, with nothing drawn.
        if not here(ctx, a) then
            layer.hide(ctx)
            return nil
        end
        local accent = (a.accentName and C.accents and C.accents[a.accentName]) or a.accent
        -- What reads on the accent's disc, and the countdown's color (darker in light mode).
        local onAccent = colors.onAccentFor(C, a.accentName, a.accent)
        local ink = colors.accentText(C, a.accentName, a.accent, accent)
        local inner = WIDTH - 2 * PAD
        local lines = titleLines(ctx, a.title, inner)
        local lead = alert.lead(a, now)

        local heading = { key = "heading", gap = 3, center = false, grow = 1 }
        if lead ~= "" then
            heading[#heading + 1] = ui.text{ key = "lead", text = lead, size = 24, weight = "bold", color = ink,
                lines = 1, maxWidth = inner - MARK - 16 }
        end
        if a.detail ~= "" then
            heading[#heading + 1] = ui.text{ key = "detail", text = a.detail, size = 14, color = C.muted,
                lines = 1, maxWidth = inner - MARK - 16 }
        end
        local buttons
        if a.url then
            local url = a.url
            local fill, label = colors.accentButton(C, a.accentName, a.accent, accent)
            buttons = { key = "buttons", w = inner, gap = 12,
                button("dismiss", "Dismiss", nil, C.field, C.text, C.hover, function(next) answer(next) end),
                ui.box{ key = "space", grow = 1, h = 1, decorative = true },
                button("open", a.button, a.symbol, fill, label, nil,
                    function(next) answer(next, function() omniwm.open(url) end) end) }
        else
            buttons = { key = "buttons", w = inner, gap = 12,
                ui.box{ key = "space", grow = 1, h = 1, decorative = true },
                button("dismiss", "Dismiss", nil, C.field, C.text, C.hover, function(next) answer(next) end) }
        end
        local content = { key = "body", w = WIDTH, gap = GAP, pad = PAD, center = false, radius = RADIUS,
            ui.row{ key = "top", w = inner, gap = 16,
                ui.stack{ key = "mark", w = MARK, h = MARK, radius = MARK / 2, fill = accent,
                    ui.symbol{ name = a.symbol, size = 24, weight = "semibold", color = onAccent } },
                ui.column(heading) },
            ui.text{ key = "title", text = a.title, size = TITLE, weight = "bold", color = C.text,
                lines = 2, maxWidth = inner },
            ui.row(buttons) }
        local height = 2 * PAD + MARK + 2 * GAP + lines * math.ceil(TITLE * 1.2) + BUTTON_H

        local motion = { response = 0.34, bounce = 0.22 }
        -- Escape dismisses it, as the Dismiss button does.
        local outer = { key = "card" .. ctx.state.alertSeq, align = "center",
            focusable = true, keys = { "escape" }, onKey = onKey,
            appear = { opacity = 0, scale = 0.9, animate = motion }, exit = { opacity = 0, scale = 0.96, animate = 0.15 } }
        local card
        if C.style.liquidBlur then
            local look = colors.liquidLook(C, C.sheet, C.style.sheetBlur)
            -- A glow in the alert's color, so it reads as more than another notice.
            look.shadow, look.shadowRadius, look.shadowOffset = accent, 36, { x = 0, y = 0 }
            card = liquid(outer, WIDTH, height, RADIUS, look, ui.column, content, ui)
        else
            content.fill, content.border, content.borderWidth = C.banner, accent, 2
            content.shadow, content.shadowRadius = accent, 36
            outer.w, outer.h = WIDTH, height
            outer[1] = ui.column(content)
            card = ui.stack(outer)
        end
        local width, h = island.size.w, island.size.h
        return ui.stack{ key = "alert", w = width, h = h, align = "center",
            -- A light dim over the display, which lets clicks through to the windows below.
            ui.box{ key = "dim", w = width, h = h, fill = "#00000033", decorative = true,
                appear = { opacity = 0, animate = 0.3 }, exit = { opacity = 0, animate = 0.2 } },
            card }
    end

    return layer
end
