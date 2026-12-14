--!nonstrict
-- Notices: the `show` and `hide` triggers, and the layer that draws the current one. A notice
-- with a window (windowX/Y/W/H) sits at the bottom of that window (top with shell var
-- signpost.noticePosition = "top"), else at the top of the display, or where shell var
-- signpost.position.notice puts it (placement.luau).
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.

local message = require("./message")
local looks = require("./looks")
local colors = require("./colors")
local context = require("./context")
local placement = require("./placement")

-- Runs init.luau command `name` from a click. OmniWM 0.9 takes such a click only from a bar,
-- popout or drawer, not from an island, and raises an error: then the click opens the command
-- palette's commands instead, where the command is.
local function invoke(omniwm, name: string)
    if not pcall(omniwm.invokeFlexCommand, name) then
        omniwm.run("open-command-palette commands")
    end
end

local DEFAULT_SYMBOL = "bell.fill"
local WINDOW_INSET = 28 -- gap between a window notice and the window's edge (top or bottom)
-- The pointer on a notice keeps it up; once it leaves, the notice stays this long at most.
local RESUME = 4
local HOVER_GRACE = 0.3 -- seconds off the notice before it counts as left
local CLOSE = 20 -- the close button's size, over the card's top left corner as on macOS

return function(deps)
    local ui, omniwm, json = deps.ui, deps.omniwm, deps.json
    local DECORATIVE = looks.decorative(ui)
    local layer = {}

    local function stopTimer(state)
        if state.timer then
            state.timer:cancel()
            state.timer = nil
        end
    end

    function layer.hide(ctx)
        local state = ctx.state
        stopTimer(state)
        state.notice = nil
        state.hovered = nil
        state.onReplaced = nil
    end

    -- Takes the current notice down in `seconds`. False (and logged) when OmniShell refuses the timer.
    local function arm(state, seconds: number): boolean
        stopTimer(state)
        state.armed = (state.armed or 0) + 1
        local armed = state.armed
        local timer, timerErr = omniwm.after(seconds, function()
            if state.armed == armed then
                state.timer = nil
                state.notice = nil
                state.hovered = nil
                state.onReplaced = nil
            end
        end)
        if not timer then
            omniwm.log("signpost: notice timer: " .. tostring(timerErr))
            return false
        end
        state.timer = timer
        return true
    end

    -- The pointer came onto the notice (`on`) or left it: the notice waits while it is there,
    -- and goes RESUME seconds (or its own, if shorter) after it leaves. `seq`, when given, is the
    -- notice the card showed: a card that goes because a new notice replaced it sends "ended",
    -- which is no reason to cut the new one short. Nor is a leave without an enter.
    function layer.hover(ctx, on: boolean, seq: number?)
        local state = ctx.state
        if not state.notice then return end
        if seq ~= nil and seq ~= state.seq then return end
        if not on and not state.hovered then return end
        state.hovered = on or nil
        if on then
            stopTimer(state)
        elseif not arm(state, math.min(state.notice.seconds, RESUME)) then
            layer.hide(ctx)
        end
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
        layer.present(ctx, notice)
    end

    -- Shows a checked notice (message.check) if it is for this display; true when it did.
    -- `opts.polite`: an automatic notice (an update, a component's alert) that waits, false,
    -- while another notice is up, instead of replacing it. `opts.onReplaced`: called if a later
    -- notice takes this one down before its time is up or anyone closed it, so its caller can
    -- take back "shown" and try again.
    function layer.present(ctx, notice: message.Notice, opts: any?): boolean
        if not context.isTarget(ctx, message, notice.display) then return false end
        local state = ctx.state
        if opts and opts.polite and state.notice ~= nil then return false end
        local replaced = if state.notice ~= nil then state.onReplaced else nil
        layer.hide(ctx)
        if replaced then replaced() end
        state.seq = (state.seq or 0) + 1
        -- No timer, no way to take the notice down: skip it rather than leave it up.
        if not arm(state, notice.seconds) then return false end
        state.notice = notice
        state.onReplaced = opts and opts.onReplaced
        return true
    end

    -- The close button, shown while the pointer is on the notice: a small round button on the
    -- card's top left corner, as on macOS's notifications. Material on the outer stack and tint on
    -- the inner body (as in frost.luau), so Reduce Transparency stays opaque.
    local function closeButton(C)
        return ui.stack{ key = "close", w = CLOSE, h = CLOSE, radius = CLOSE / 2, align = "topLeading",
            dx = -3, dy = -3, material = "thin", blurRadius = C.style.blur, shadow = C.shadow, shadowRadius = 4, help = "Dismiss",
            appear = { opacity = 0, scale = 0.6, animate = 0.15 }, exit = { opacity = 0, animate = 0.12 },
            onClick = function(next) layer.hide(next) end,
            ui.stack{ key = "body", w = CLOSE, h = CLOSE, radius = CLOSE / 2,
                fill = C.banner, border = C.bannerBorder, borderWidth = 0.5,
                ui.symbol{ name = "xmark", size = 9, weight = "bold", color = C.muted } } }
    end

    -- The notice's tree (layer.render guards it).
    local function draw(ctx, island, C, notice)
        local width, height = island.size.w, island.size.h
        local m = {
            title = notice.title, text = notice.text, detail = notice.detail, bundle = notice.bundle,
            symbol = notice.symbol or DEFAULT_SYMBOL,
            -- A named accent follows the theme's system color (lighter or darker with the mode).
            accent = notice.accentName and C.accents and C.accents[notice.accentName] or notice.accent,
            measure = ctx.format and ctx.format.measure,
        }
        -- What reads on the accent, and the accent for text on the card (darker in light mode).
        m.onAccent = colors.onAccentFor(C, notice.accentName, notice.accent)
        m.ink = colors.accentText(C, notice.accentName, notice.accent, m.accent)
        local look = notice.look or layer.savedLook(ctx, C)
        -- At the window: bottom centre (or top centre, see noticePosition), inside the part of the
        -- window on this display, between the menu bar and the Dock; at the top of the display
        -- when the card wouldn't fit there (window mostly off-screen, too short or too narrow).
        local place = notice.window and message.windowPlacement(notice.window, width,
            message.usableBottom(island.usableRect, height), (island.menuBar or 0) + 8,
            looks.height(look, C, m), WINDOW_INSET, looks.width(look, C, m))
        local build, props = looks.build(look, m, { ui = if place then DECORATIVE else ui, raw = ui, C = C })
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
        -- A click hides the notice; with a command, it runs that init.luau command first (or
        -- opens the palette where it is: invoke).
        local command = notice.command
        if command then
            props.cursor = "pointer"
            props.onClick = function(next)
                invoke(omniwm, command)
                layer.hide(next)
            end
        else
            props.onClick = function(next) layer.hide(next) end
        end
        -- The HUD has its own spot, low in the middle as on older macOS; the other looks the top.
        local hud = look == "hud"
        local pos = placement.read(ctx.data.vars, if hud then "hud" else "notice", if hud then "bottom" else "top")
        local gap = height - message.usableBottom(island.usableRect, height)
        -- Only straight below the middle is the HUD lifted; in the bottom corners it sits low.
        local dx, dy = placement.offset(pos, message.noticeTop(island.menuBar),
            gap + (if hud and pos.align == "bottom" then placement.HUD_LIFT else 18))
        props.align, props.dx, props.dy = pos.align, dx, dy
        if placement.flips(pos, "top") then message.mirrorMotion(props) end
        -- The card and its close button in one piece: the pointer on it keeps the notice up.
        local seq = ctx.state.seq
        local piece = { key = props.key, align = props.align, dx = props.dx, dy = props.dy,
            appear = props.appear, exit = props.exit, hoverGrace = HOVER_GRACE,
            onHover = function(next, event)
                -- Only "began" and "ended" say where the pointer is; "changed" is it moving on the card.
                if event.phase == "began" then
                    layer.hover(next, true, seq)
                elseif event.phase == "ended" then
                    layer.hover(next, false, seq)
                end
            end }
        props.key, props.align, props.dx, props.dy, props.appear, props.exit = "card", nil, nil, nil, nil, nil
        piece[1] = build(props)
        if ctx.state.hovered then piece[2] = closeButton(C) end
        return ui.stack{ key = "notice", w = width, h = height, align = "top", ui.stack(piece) }
    end

    -- The current notice in colors `C`. A notice that fails to draw is logged and taken down, so
    -- it can't take the rest of the island with it (or log on every render).
    function layer.render(ctx, island, C)
        local notice = ctx.state.notice
        if not notice then return nil end
        local ok, tree = pcall(draw, ctx, island, C, notice)
        if ok then return tree end
        omniwm.log("signpost: notice " .. tostring(notice.look or "") .. ": " .. tostring(tree))
        layer.hide(ctx)
        return nil
    end

    return layer
end
