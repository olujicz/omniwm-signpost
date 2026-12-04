--!nonstrict
--!nolint FunctionUnused
-- (render and trigger are called by OmniShell, not from this file.)
-- Island root: short notices under the menu bar, the shell version of TileCue's notices.
-- Driven by triggers (any tool, init.luau or the signpost-notice command):
--   omniwmctl shell trigger signpost show '<json>'   fields: title (required), text, detail, bundle,
--                                               symbol, accent, look, seconds, display
--   omniwmctl shell trigger signpost look <pill|glass|banner|chip|hud>   default look, kept across restarts
--   omniwmctl shell trigger signpost style <glass|solid>   kept across restarts
--   omniwmctl shell trigger signpost hide
--   omniwmctl shell trigger signpost sheet <toggle|open|close>   the cheat sheet (Hyper+/, bound by setup.luau);
--                                               click a row, or type and press Return, to run it
--   omniwmctl shell trigger signpost mode <name>       keyboard mode (setup.luau sends it)
--   omniwmctl shell trigger signpost meeting <off|json>   meeting-mode chip (setup.luau sends it);
--                                               fields: app, bundle, display
-- Without `display` a notice shows on the focused display only. With windowX/Y/W/H (display
-- top-left points; init.luau sends them) it sits at the bottom of that window (top with shell
-- var signpost.noticePosition = "top"), else at the top of the display.
-- The island envelope covers the whole display (shell.luau); empty areas pass clicks through.
-- On niri workspaces a column map shows briefly at the bottom when the focused column changes
-- (shell var signpost.columnMap = "off" turns it off); with Visible Containers on, the columns
-- that fit on screen are half lit.
-- Components listed under `island.components` in shell.luau show in a strip at the top of the
-- display, split around the notch; click one to open its expanded view below.

local message = require("@self/message")
local search = require("@self/sheet/search")
local view = require("@self/sheet/view")
local sheetData = require("@self/sheet/data")
local run = require("@self/sheet/run")
local mode = require("@self/mode")
local components = require("@self/components")
local columnmap = require("@self/columnmap")
local frost = require("@self/frost")
local liquid = require("@self/liquid")

-- The style's spring (colors.luau); render sets it with C.
local MOTION = { response = 0.32, bounce = 0.08 }
local SOFT = { response = 0.42, bounce = 0.08 }
local colors = require("@self/colors")
-- The colors for the tree being built: render sets them from the shell vars each time.
local C = colors.themed
local DEFAULT_SYMBOL = "bell.fill"
local WINDOW_INSET = 28 -- gap between a window notice and the window's edge (top or bottom)

local function hide(ctx)
    local state = ctx.state
    if state.timer then
        state.timer:cancel()
        state.timer = nil
    end
    state.notice = nil
end

-- The notice looks build with U: plain `ui`, or (for notices on a window) constructors that mark
-- every node decorative, so the notice never takes the clicks meant for the window under it.
local DECORATIVE = setmetatable({}, { __index = function(_, name)
    local make = ui[name]
    return function(props)
        props.decorative = true
        return make(props)
    end
end })
local U = ui

local function icon(m, size: number)
    if not m.bundle then return nil end
    return U.icon{ key = "icon", app = m.bundle, w = size, h = size, placeholder = "app.dashed" }
end

local function muted(text: string, size: number, maxWidth: number)
    if text == "" then return nil end
    return U.text{ key = "detail", text = text, size = size, color = C.muted, maxWidth = maxWidth }
end

local function body(text: string, size: number, weight: string, maxWidth: number)
    if text == "" then return nil end
    return U.text{ key = "text", text = text, size = size, weight = weight, color = C.text, maxWidth = maxWidth }
end

-- Append the non-nil items of `items` to `t` (nil holes would end the child list).
local function push(t, ...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil then t[#t + 1] = v end
    end
    return t
end

-- The glass for liquid.luau: the style's tint, shadow, blur and optics.
local function liquidLook()
    return colors.liquidLook(C, C.glass, C.style.liquidBlur)
end

-- Props that place a piece (they go on liquid.luau's outer stack, not on its content).
local PLACING = { "key", "align", "dx", "dy", "appear", "exit", "onClick", "decorative" }

-- A notice look on native Liquid Glass (liquid.luau): `build` and `props` make the content of a
-- w × h piece; noticeLayer adds the placing props, which go on the outer stack.
local function onLiquid(build, props, w: number, h: number, radius: number, align: string?, look: any?)
    -- Taken now: U is the decorative set only while the look is built.
    local k = { box = U.box, stack = U.stack, glass = ui.glass, shape = ui.shape }
    return function(p)
        local outer = {}
        for _, name in PLACING do
            outer[name] = p[name]
            p[name] = nil
        end
        p.align = align
        return liquid(outer, w, h, radius, look or liquidLook(), build, p, k)
    end, props
end

-- The width of the widest of `texts` ({ text, size, weight? }), at most `max`: measured with
-- ctx.format.measure (m.measure) when there is one, else estimated (message.estimateWidth). Parentheses keep the width only
-- (measure also returns the height).
local function textWidth(m, texts, max: number): number
    local w = 0
    for _, t in texts do
        if t[1] ~= "" then
            w = math.max(w, if m.measure then (m.measure(t[1], { size = t[2], weight = t[3] }))
                else message.estimateWidth(t[1], t[2], t[3]))
        end
    end
    return math.min(max, math.ceil(w) + 2)
end

-- A frosted look on native glass, so the windows behind are blurred (a frosted material only
-- blurs Signpost's own layers): the piece's own fill, outline and shadow move onto the glass
-- cover. `props` are a frosted look's; w × h is its size. Used by the solid style's see-through
-- looks and by the pill in either style.
-- `base`: a tint on the glass itself, under the piece's own fill.
local function onNative(build, props, w: number, h: number, align: string?, base: string?)
    local look = { fill = base or "#00000000", cover = props.fill, edge = props.border, edgeWidth = props.borderWidth,
        blur = C.style.nativeBlur or C.style.liquidBlur, shadow = props.shadow or "#00000000",
        shadowRadius = if props.shadowRadius then math.min(props.shadowRadius, 20) else nil,
        shadowOffset = props.shadowOffset }
    local radius = props.radius
    for _, k in { "material", "fill", "border", "borderWidth", "shadow", "shadowRadius", "shadowOffset", "radius" } do
        props[k] = nil
    end
    return onLiquid(build, props, w, h, radius, align, look)
end

-- The sum of `widths` (nil skipped) plus `gap` between them and `pad` on both sides.
local function rowWidth(pad: number, gap: number, widths: { number? }): number
    local w, n = 2 * pad, 0
    for _, x in widths do
        if x then
            w += x
            n += 1
        end
    end
    return w + math.max(0, n - 1) * gap
end

-- Each look returns a constructor and its props; render places it under the menu bar.
local LOOKS = {}

-- Dark capsule with an accent outline.
function LOOKS.pill(m)
    local props = push({
        key = "pill", h = 44, gap = 10, pad = 12, radius = 22,
        material = "popover", fill = C.pill, border = m.accent, borderWidth = 1.5,
        shadow = C.shadow, shadowRadius = 18, shadowOffset = { x = 0, y = 6 },
        appear = { opacity = 0, dy = -14, scale = 0.92, animate = MOTION },
        exit = { opacity = 0, dy = -10, animate = 0.16 },
    }, icon(m, 26),
        U.symbol{ key = "symbol", name = m.symbol, size = 15, weight = "semibold", color = m.accent, w = 18 },
        U.text{ key = "label", text = m.title, size = 14, weight = "bold", color = m.accent, lines = 1, maxWidth = 200 },
        body(m.text, 14, "medium", 200),
        muted(m.detail, 12, 220))
    local w = rowWidth(12, 10, {
        if m.bundle then 26 else nil, 18,
        textWidth(m, { { m.title, 14, "bold" } }, 200),
        if m.text ~= "" then textWidth(m, { { m.text, 14, "medium" } }, 200) else nil,
        if m.detail ~= "" then textWidth(m, { { m.detail, 12 } }, 220) else nil,
    })
    return onNative(U.row, props, w, 44)
end

-- Solid style's glass: frosted, no outline, coloured glow; the title sits in a tinted badge.
local function solidGlass(m)
    local props = push({
        key = "glass", h = 50, gap = 12, pad = 10, radius = 25,
        material = "glass", fill = C.glass,
        shadow = colors.alpha(m.accent, "73"), shadowRadius = 26, shadowOffset = { x = 0, y = 4 },
        appear = { opacity = 0, scale = 0.85, dy = -6, animate = MOTION },
        exit = { opacity = 0, scale = 0.94, animate = 0.18 },
    }, icon(m, 30),
        U.row{ key = "badge", h = 28, gap = 6, pad = 10, radius = 14, fill = colors.alpha(m.accent, "33"),
            U.symbol{ name = m.symbol, size = 13, weight = "bold", color = m.accent, w = 16 },
            U.text{ text = m.title, size = 13, weight = "bold", color = m.accent, lines = 1, maxWidth = 200 } },
        body(m.text, 15, "semibold", 200),
        muted(m.detail, 12, 200),
        U.box{ key = "end", w = 2, h = 1 })
    local w = rowWidth(10, 12, {
        if m.bundle then 30 else nil,
        rowWidth(10, 6, { 16, textWidth(m, { { m.title, 13, "bold" } }, 200) }),
        if m.text ~= "" then textWidth(m, { { m.text, 15, "semibold" } }, 200) else nil,
        if m.detail ~= "" then textWidth(m, { { m.detail, 12 } }, 200) else nil,
        2,
    })
    return onNative(U.row, props, w, 50, nil, C.glassBase)
end

-- The glass notice hugs its text on native glass (a glass body needs its size up front, so the
-- text is measured with ctx.format.measure when there is one, else estimated):
-- title on the first line, text and detail on the second, cut short with "…" past NOTICE_MAX.
local NOTICE_MIN, NOTICE_MAX = 160, 400
local NOTICE_H = 48
local NOTICE_PAD = 16

-- Liquid Glass capsule, like macOS's own heads-up notices: plain text, accent only on the symbol.
-- With an app, the symbol sits as a badge on its icon, as on the HUD.
function LOOKS.glass(m)
    if C.style.name == "solid" then return solidGlass(m) end
    local markW = 30
    local chrome = 2 * NOTICE_PAD + markW + 12
    local textMax = NOTICE_MAX - chrome
    local second = if m.text ~= "" and m.detail ~= "" then m.text .. " · " .. m.detail
        elseif m.text ~= "" then m.text else m.detail
    local textW = textWidth(m, { { m.title, 13, "semibold" }, { second, 11 } }, textMax)
    local w = math.clamp(chrome + textW, NOTICE_MIN, NOTICE_MAX)
    local lines = push({ key = "lines", gap = 1, align = "leading", center = false, w = w - chrome,
        U.text{ key = "label", text = m.title, size = 13, weight = "semibold", color = C.text, lines = 1, maxWidth = textW },
    }, if second ~= "" then U.text{ key = "second", text = second, size = 11, color = C.muted, lines = 1, maxWidth = textW }
        else nil)
    local mark = if m.bundle
        then U.stack{ key = "mark", w = markW, h = markW,
            icon(m, 28),
            U.stack{ key = "badge", w = 16, h = 16, radius = 8, fill = m.accent, align = "bottomTrailing", dx = 3, dy = 3,
                U.symbol{ name = m.symbol, size = 8, weight = "bold", color = C.onAccent } } }
        else U.symbol{ key = "mark", name = m.symbol, size = 18, weight = "semibold", color = m.accent, w = markW }
    local props = { key = "glass", gap = 12,
        appear = { opacity = 0, scale = 0.9, dy = -8, animate = MOTION },
        exit = { opacity = 0, scale = 0.96, dy = -4, animate = 0.18 },
        -- With the gap, NOTICE_PAD points from each edge (a row's `pad` would also squeeze the lines).
        U.box{ key = "start", w = NOTICE_PAD - 12, h = 1 },
        mark,
        U.column(lines),
        U.box{ key = "end", w = NOTICE_PAD - 12, h = 1 },
    }
    return onLiquid(U.row, props, w, NOTICE_H, NOTICE_H / 2)
end

-- The glass style's banner, like a macOS notification on native glass: the app's icon (or the
-- symbol), a bold title and the text below it; accent only on the symbol,
-- which sits as a badge on the app's icon.
local BANNER_H, BANNER_MAX = 64, 420
local function glassBanner(m, subtitle: string)
    local markW = 38
    local chrome = 2 * 14 + markW + 12
    local textW = textWidth(m, { { m.title, 13, "semibold" }, { subtitle, 13 } }, BANNER_MAX - chrome - 20)
    local w = math.max(240, chrome + textW + 20)
    local lines = push({ key = "lines", gap = 2, align = "leading", center = false, w = w - chrome,
        U.text{ key = "title", text = m.title, size = 13, weight = "semibold", color = C.text, lines = 1,
            maxWidth = textW },
    }, if subtitle ~= "" then U.text{ key = "subtitle", text = subtitle, size = 13, color = C.text, lines = 1,
        maxWidth = textW } else nil)
    local mark = if m.bundle
        then U.stack{ key = "mark", w = markW, h = markW,
            icon(m, 36),
            U.stack{ key = "badge", w = 18, h = 18, radius = 9, fill = m.accent, align = "bottomTrailing", dx = 3, dy = 3,
                U.symbol{ name = m.symbol, size = 9, weight = "bold", color = C.onAccent } } }
        else U.stack{ key = "mark", w = markW, h = markW, radius = 9, fill = colors.alpha(m.accent, "2e"),
            U.symbol{ name = m.symbol, size = 18, weight = "semibold", color = m.accent } }
    local props = { key = "banner", gap = 12,
        appear = { opacity = 0, dy = -16, scale = 0.96, animate = MOTION },
        exit = { opacity = 0, dy = -10, animate = 0.18 },
        U.box{ key = "start", w = 14 - 12, h = 1 },
        mark,
        U.column(lines),
    }
    return onLiquid(U.row, props, w, BANNER_H, 18)
end

-- Notification-style card: accent bar, big icon, two lines.
function LOOKS.banner(m)
    local subtitle = if m.text ~= "" and m.detail ~= "" then m.text .. " · " .. m.detail
        else if m.text ~= "" then m.text else m.detail
    if C.style.liquidBlur then return glassBanner(m, subtitle) end
    local lines = push({ key = "lines", gap = 3, align = "leading",
        U.row{ gap = 6,
            U.symbol{ name = m.symbol, size = 13, weight = "bold", color = m.accent },
            U.text{ text = m.title, size = 15, weight = "bold", color = m.accent } },
    }, if subtitle ~= "" then U.text{ text = subtitle, size = 13, color = C.text, maxWidth = 320 } else nil)
    return U.row, push({
        key = "banner", h = 64, gap = 12, pad = 12, radius = 16, fill = C.banner,
        border = C.bannerBorder, borderWidth = 1,
        shadow = C.shadowStrong, shadowRadius = 22, shadowOffset = { x = 0, y = 8 },
        appear = { opacity = 0, dy = -24, animate = SOFT },
        exit = { opacity = 0, dy = -18, animate = 0.18 },
        U.box{ key = "bar", w = 4, h = 40, radius = 2, fill = m.accent },
    }, icon(m, 38), U.column(lines))
end

-- Small and quiet: a dot and one line of text.
function LOOKS.chip(m)
    local line = if m.text ~= "" then m.title .. " · " .. m.text else m.title
    if m.detail ~= "" then line ..= " · " .. m.detail end
    local props = {
        key = "chip", h = 28, gap = 7, pad = 10, radius = 14, fill = C.chip,
        appear = { opacity = 0, scale = 0.9, animate = MOTION },
        exit = { opacity = 0, animate = 0.14 },
        U.box{ key = "dot", w = 8, h = 8, radius = 4, fill = m.accent },
        U.text{ key = "text", text = line, size = 12, weight = "semibold", color = C.text, maxWidth = 360, lines = 1 },
    }
    -- On native glass: padding, dot and gap, then the text, measured.
    local w = 2 * 10 + 8 + 7 + textWidth(m, { { line, 12, "semibold" } }, 360)
    if C.style.nativeBlur then return onNative(U.row, props, w, 28) end
    props.fill, props.radius, props.pad = nil, nil, nil
    table.insert(props, 1, U.box{ key = "start", w = 10 - 7, h = 1 })
    props[#props + 1] = U.box{ key = "end", w = 10 - 7, h = 1 }
    return onLiquid(U.row, props, w, 28, 14)
end

-- Big square HUD, like the macOS volume overlay.
local function frostedHud(m)
    local mark = if m.bundle
        then U.stack{ key = "mark", w = 52, h = 52,
            icon(m, 46),
            U.stack{ w = 22, h = 22, radius = 11, fill = m.accent, align = "bottomTrailing",
                U.symbol{ name = m.symbol, size = 11, weight = "bold", color = C.onAccent } } }
        else U.symbol{ key = "mark", name = m.symbol, size = 40, weight = "semibold", color = m.accent }
    return U.column, push({
        key = "hud", w = 200, h = 150, gap = 6, pad = 12, radius = 22, align = "center",
        material = "popover", fill = C.hud,
        shadow = C.shadowStrong, shadowRadius = 24, shadowOffset = { x = 0, y = 8 },
        appear = { opacity = 0, scale = 0.8, animate = MOTION },
        exit = { opacity = 0, scale = 0.9, animate = 0.18 },
        mark,
        U.text{ key = "label", text = m.title, size = 16, weight = "bold", color = m.accent },
    }, body(m.text, 12, "regular", 166), muted(m.detail, 11, 166))
end

-- The glass style's HUD sits on native Liquid Glass: its size is fixed.
function LOOKS.hud(m)
    local build, props = frostedHud(m)
    if C.style.nativeBlur then return onNative(build, props, props.w, props.h, "center") end
    local w, h, radius = props.w, props.h, props.radius
    props.material, props.fill, props.radius = nil, nil, nil
    props.shadow, props.shadowRadius, props.shadowOffset = nil, nil, nil
    return onLiquid(build, props, w, h, radius, "center")
end

-- The look and style the widget keeps, read from the store once and then kept in ctx.state
-- (false: none saved); the `look` and `style` triggers set both.
local function saved(ctx, name: string): any
    local state = ctx.state
    if state[name] == nil then
        local value = omniwm.store.get(name)
        state[name] = if value == nil then false else value
    end
    return state[name] or nil
end

local function savedLook(ctx): string
    local look = saved(ctx, "look")
    if type(look) == "string" and message.isLook(look) then return look end
    return C.style.defaultLook
end

-- The style the widget keeps ("glass" or "solid"); set by the `style` trigger.
local function savedStyle(ctx): string?
    local style = saved(ctx, "style")
    return if colors.isStyle(style) then style else nil
end

-- The globally focused workspace's id (its raw name), to find the bar that holds it.
local function focusedWorkspace(ctx): string?
    for _, w in ctx.data.workspaces or {} do
        if w.focused then return w.id end
    end
    return nil
end

-- This display's active workspace (its raw name), from the island's navigation snapshot; there
-- even when the display has no workspace bar.
local function navWorkspace(island): string?
    local nav = island and island.navigation
    return if nav and nav.workspace ~= nil then tostring(nav.workspace) else nil
end

local function show(ctx, raw: string)
    local notice, err = message.parse(raw, json.decode)
    if not notice then
        omniwm.log("signpost: " .. tostring(err))
        return
    end
    local island = ctx.data.island
    if not island then return end
    local bar = ctx.data.bar
    if not message.isTarget(notice, island.display, bar and bar.workspaces, focusedWorkspace(ctx),
        bar and bar.monitorId, navWorkspace(island)) then return end
    local state = ctx.state
    hide(ctx)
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

-- Cheat sheet ---------------------------------------------------------------------------

local function closeSheet(ctx)
    local state = ctx.state
    state.sheet = false
    state.query = ""
end

-- Only the focused display's instance opens; every other display closes its sheet.
local function sheet(ctx, value: string?)
    local action, display = message.sheetCommand(value)
    local island = ctx.data.island
    local bar = ctx.data.bar
    -- A hidden island (fullscreen app) doesn't open: the sheet would pop up later, unasked.
    local here = island ~= nil and island.visible ~= false and message.isTarget({ display = display } :: any,
        island.display, bar and bar.workspaces, focusedWorkspace(ctx), bar and bar.monitorId, navWorkspace(island))
    local open = if action == "close" then false
        elseif action == "open" then here
        else here and not ctx.state.sheet
    if open then
        ctx.state.sheet = true
        ctx.state.query = ""
    else
        closeSheet(ctx)
    end
end

-- The model is rebuilt only when the payload or the query changes.
local function sheetModel(ctx)
    local state = ctx.state
    -- Reassemble (and hash ~7 KB) only when the version stamp changes: render has an 8 ms budget.
    -- Nil while a set is incomplete or mid-publish: keep the last good model then.
    local vars = ctx.data.vars or {}
    -- A set that didn't assemble (a chunk missing or never sent) is remembered by its cheap key,
    -- so it isn't joined and hashed again on every render until something changes.
    local stamp = vars["signpost.sheet.version"]
    local raw = nil
    if stamp ~= state.stamp then
        local key = sheetData.key(vars)
        if key ~= state.badKey then
            raw = sheetData.assemble(vars)
            state.badKey = if raw then nil else key
        end
    end
    if raw and state.rawKey ~= raw then
        state.stamp = stamp
        local ok, data = pcall(json.decode, raw)
        if ok and type(data) == "table" then
            state.rawKey = raw
            local prefs = if type(data.prefs) == "table" then data.prefs else {}
            state.base = search.make(data, prefs)
            state.followMode = prefs.followMode ~= false
            state.followLayout = prefs.followLayout ~= false
            state.runs = prefs.runActions ~= false
            state.filterKey = nil
        else
            omniwm.log("signpost: cheat-sheet data: " .. tostring(data))
        end
    end
    if not state.base then
        state.base = search.make({}, {})
        state.filterKey = nil
    end
    local query = state.query or ""
    if state.filterKey ~= query then
        state.filterKey = query
        state.filtered = search.filter(state.base, query)
    end
    return state.filtered
end

-- Close the sheet, then run the command: the action goes to the window that had focus before.
local function runCommand(ctx, command: string)
    closeSheet(ctx)
    omniwm.run(command)
end

-- Esc clears a non-empty query, else closes.
local function escape(ctx)
    local state = ctx.state
    if (state.query or "") ~= "" then
        state.query = ""
        state.inputSeq = (state.inputSeq or 0) + 1 -- a fresh field, so the text really clears
    else
        closeSheet(ctx)
    end
end

local SHEET_ENV = {
    onChange = function(ctx, e)
        local text = e.text or ""
        -- The field is multiline (no focus ring); Return must not add a line. Strip it and
        -- remount the field with the clean text, since the shell won't change a field being edited.
        if string.find(text, "[\r\n]") then
            text = string.gsub(text, "[\r\n]", "")
            ctx.state.inputSeq = (ctx.state.inputSeq or 0) + 1
            -- Return runs the marked row (the first match) once something is typed.
            local command = ctx.state.returnCommand
            if command and text ~= "" and text == (ctx.state.query or "") then
                runCommand(ctx, command)
                return
            end
        end
        ctx.state.query = text
    end,
    onCancel = function(ctx) escape(ctx) end,
    onKey = function(ctx, e)
        if e.key == "escape" then escape(ctx) end
    end,
    onOutside = function(ctx) closeSheet(ctx) end,
    onRun = function(ctx, command: string) runCommand(ctx, command) end,
}

function trigger(ctx, event)
    if event.source == "host" then return end
    if event.name == "show" then
        show(ctx, event.value or "")
    elseif event.name == "look" then
        local look = event.value or ""
        if message.isLook(look) then
            omniwm.store.set("look", look)
            ctx.state.look = look
        else
            omniwm.log("signpost: unknown look: " .. look)
        end
    elseif event.name == "style" then
        local style = event.value or ""
        if colors.isStyle(style) then
            omniwm.store.set("style", style)
            ctx.state.style = style
        else
            omniwm.log("signpost: unknown style: " .. style)
        end
    elseif event.name == "hide" then
        hide(ctx)
    elseif event.name == "sheet" then
        sheet(ctx, event.value)
    elseif event.name == "meeting" then
        local value = event.value or "off"
        if value == "off" then
            ctx.state.meeting = nil
        else
            local ok, data = pcall(json.decode, value)
            if ok and type(data) == "table" then
                ctx.state.meeting = data
            else
                omniwm.log("signpost: meeting chip: " .. tostring(data))
            end
        end
    elseif event.name == "mode" then
        -- The first word; older setups sent a display after it, which no one needs.
        ctx.state.mode = string.match(event.value or "", "^(%S+)") or "normal"
    end
end

-- The focused workspace's layout ("niri" or "dwindle"): the island's navigation snapshot,
-- else this display's bar.
local function focusedLayout(ctx): string?
    local island = ctx.data.island
    local nav = island and island.navigation
    if nav and nav.layout then return nav.layout end
    local bar = ctx.data.bar
    return bar and bar.layout
end

-- The keyboard mode now: the bar reports its kind live (when this display has a native bar);
-- the trigger from setup.luau carries a named mode's name and covers displays without a bar.
local function currentMode(ctx): string?
    local bar = ctx.data.bar
    local kind = bar and bar.style and bar.style.keyboardMode
    if kind == "named" then return ctx.state.mode or "named" end
    return kind or ctx.state.mode
end

-- Card heights of the looks, to check a window notice fits inside the window, and about how
-- wide they are at the least, to check the window has room for one across.
local LOOK_HEIGHT = { pill = 44, glass = NOTICE_H, banner = 64, chip = 28, hud = 150 }
local LOOK_WIDTH = { pill = 220, glass = NOTICE_MIN, banner = 240, chip = 140, hud = 200 }
local CHIP_H = 26 -- the meeting chip's height (meetingLayer)

-- `chipShown`: this display shows the meeting chip, so a notice at the top goes under it.
local function noticeLayer(ctx, island, chipShown: boolean)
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
    local look = notice.look or savedLook(ctx)
    local top = message.noticeTop(island.menuBar, if chipShown then CHIP_H else nil)
    -- At the window: bottom centre (or top centre, see noticePosition), inside the part of the
    -- window on this display, between the menu bar and the Dock; at the top of the display when
    -- the card wouldn't fit there (window mostly off-screen, too short or too narrow).
    local place = notice.window and message.windowPlacement(notice.window, width,
        message.usableBottom(island.usableRect, height), (island.menuBar or 0) + 8,
        if look == "glass" and C.style.name == "solid" then 50 else LOOK_HEIGHT[look] or 64, WINDOW_INSET,
        LOOK_WIDTH[look])
    -- U is the decorative set only while the look is built; put back even if building fails.
    U = if place then DECORATIVE else ui
    local ok, build, props = pcall(LOOKS[look], m)
    U = ui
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
    props.onClick = function(next) hide(next) end
    props.align = "top"
    props.dy = top
    return ui.stack{ key = "notice", w = width, h = height, align = "top", build(props) }
end

-- Column map ----------------------------------------------------------------------------

local MAP_SECONDS = 1.3

-- Shown for a moment when the focused column, the column count or the workspace changes; not
-- for the first snapshot after loading. Only on the display that shows the focused workspace
-- (island.focused is keyboard focus, held only while the sheet is open, so it can't tell). A
-- change made while the map can't show (sheet open, display not focused) is still recorded, so
-- it doesn't flash later.
local function columnMapLayer(ctx, island)
    local state = ctx.state
    local quiet = (ctx.data.vars or {})["signpost.columnMap"] == "off" or state.sheet
        or not message.showsFocused(navWorkspace(island), focusedWorkspace(ctx))
    -- Visible Containers (per display; nil or 0 when off). Read on every render so OmniWM keeps
    -- sending it. The run's start is kept per workspace, quiet or not, so it follows scrolling.
    local nav = island.navigation
    local ws = if nav then tostring(nav.workspace) else ""
    state.mapStarts = state.mapStarts or {}
    local m = columnmap.model(nav, ctx.data.visibleContainers, state.mapStarts[ws])
    if m then state.mapStarts[ws] = m.first end
    local key = if m then m.key else ""
    if quiet then
        state.mapKey = key
        if state.mapTimer then
            state.mapTimer:cancel()
            state.mapTimer = nil
        end
        state.mapShown = false
        return nil
    end
    if key ~= state.mapKey then
        local seen = state.mapKey ~= nil
        state.mapKey = key
        if seen and m then
            if state.mapTimer then state.mapTimer:cancel() end
            state.mapTimer = omniwm.after(MAP_SECONDS, function()
                state.mapTimer = nil
                state.mapShown = false
            end)
            -- Without a timer it would never hide: show it only with one.
            state.mapShown = state.mapTimer ~= nil
        end
    end
    if not m or not state.mapShown then return nil end
    local row = { key = "segments", h = 6, gap = 5, align = "center" }
    for i = 1, m.count do
        local lit = i == m.focused
        -- A tabbed column (several windows) gets a faint outline; other on-screen columns are
        -- half lit (only with Visible Containers on).
        row[#row + 1] = ui.box{ key = "c" .. i, w = columnmap.width(m, i), h = 6, radius = 3,
            fill = if lit then C.segment elseif columnmap.inView(m, i) then C.segmentView else C.segmentDim,
            border = if m.tabs[i] > 1 and not lit then C.segmentTabs else nil, borderWidth = 1,
            animate = MOTION, decorative = true }
    end
    local width, height = island.size.w, island.size.h
    -- Above the Dock when usableRect says where it is (display-local); else near the bottom edge.
    local gap = height - message.usableBottom(island.usableRect, height)
    if C.style.liquidBlur then
        local w = 18 + 5 * (m.count - 1)
        for i = 1, m.count do
            w += columnmap.width(m, i)
        end
        return ui.stack{ key = "columnMap", w = width, h = height, align = "bottom",
            liquid({ key = "pill", dy = -(gap + 18), decorative = true,
                appear = { opacity = 0, dy = 6, animate = MOTION }, exit = { opacity = 0, animate = 0.2 } },
                w, 24, 12, liquidLook(), ui.stack, { align = "center", decorative = true, ui.row(row) }) }
    end
    return ui.stack{ key = "columnMap", w = width, h = height, align = "bottom",
        frost(ui.stack, { key = "pill", pad = 9, radius = 12, material = C.style.overlayMaterial, fill = C.overlay,
            border = C.rim, borderWidth = colors.HAIRLINE, dy = -(gap + 18), decorative = true,
            appear = { opacity = 0, dy = 6, animate = MOTION }, exit = { opacity = 0, animate = 0.2 },
            ui.row(row) }, C.style.blur) }
end

-- Meeting chip ---------------------------------------------------------------------------

-- Room for "Meeting · notices paused" at 12 pt semibold (about 150 pt), with a little to spare.
local CHIP_TEXT_W = 156

-- A quiet chip under the menu bar on the call's display while meeting mode is on. Decorative:
-- clicks go to the window under it.
local function meetingLayer(ctx, island)
    local m = ctx.state.meeting
    if not m then return nil end
    local bar = ctx.data.bar
    if not message.isTarget({ display = m.display } :: any, island.display, bar and bar.workspaces,
        focusedWorkspace(ctx), bar and bar.monitorId, navWorkspace(island)) then return nil end
    local chip = { key = "chip", h = CHIP_H, gap = 7, pad = 10, radius = 13, material = C.style.overlayMaterial, fill = C.overlay,
        border = C.rim, borderWidth = colors.HAIRLINE, dy = (island.menuBar or 0) + 6, decorative = true,
        appear = { opacity = 0, dy = -8, animate = MOTION }, exit = { opacity = 0, animate = 0.16 },
        ui.box{ key = "dot", w = 8, h = 8, radius = 4, fill = C.alert, decorative = true } }
    if type(m.bundle) == "string" then
        chip[#chip + 1] = ui.icon{ key = "icon", app = m.bundle, w = 16, h = 16, placeholder = "app.dashed",
            decorative = true }
    end
    chip[#chip + 1] = ui.text{ key = "text", text = "Meeting · notices paused", size = 12, weight = "semibold",
        color = C.text, decorative = true, lines = 1, maxWidth = CHIP_TEXT_W }
    if C.style.liquidBlur then
        -- Native glass needs the chip's width: padding, dot, the icon if any, and room for the text.
        local w = 20 + 8 + 7 + CHIP_TEXT_W + (if type(m.bundle) == "string" then 16 + 7 else 0)
        local outer = { key = "chip", dy = chip.dy, decorative = true, appear = chip.appear, exit = chip.exit }
        local content = { key = "row", gap = 7, pad = 10, center = true, decorative = true }
        for i = 1, #chip do
            content[i] = chip[i]
        end
        return ui.stack{ key = "meeting", w = island.size.w, h = island.size.h, align = "top",
            liquid(outer, w, CHIP_H, CHIP_H / 2, liquidLook(), ui.row, content) }
    end
    return ui.stack{ key = "meeting", w = island.size.w, h = island.size.h, align = "top", frost(ui.row, chip, C.style.blur) }
end

-- Island components ---------------------------------------------------------------------

local STRIP_FILL = "#000000"
local PANEL_W = 360

local function toggleComponent(ctx, id: string)
    ctx.state.component = if ctx.state.component == id then nil else id
end

-- A press outside the open panel closes it, unless another element of the island takes the
-- press: a strip chip's own click then toggles (closing its panel, or opening another).
local function closeComponent(ctx, e)
    if e and e.claimed then return end
    ctx.state.component = nil
end

local function stripItems(list, h: number, side: string?)
    local row = { key = "components" .. (side or ""), h = h, gap = 10, pad = 12, radius = h / 2,
        fill = STRIP_FILL, align = if side == "left" then "topTrailing" elseif side == "right" then "topLeading" else "top",
        appear = { opacity = 0, scale = 0.96, animate = MOTION }, exit = { opacity = 0, animate = 0.14 } }
    for _, m in list do
        local id = m.id
        row[#row + 1] = ui.component{ key = id, id = id, view = m.compact, help = m.title,
            onClick = if m.expanded then function(next) toggleComponent(next, id) end else nil }
    end
    return ui.row(row)
end

-- The strip sits on the menu bar, like a notch's island. With a notch it splits into two halves
-- that hug it; else one capsule in the middle.
local function componentLayer(ctx, island)
    local list = components.mounts(ctx.data.components, ctx.data.catalog)
    if #list == 0 then
        ctx.state.component = nil
        return nil
    end
    local width, height = island.size.w, island.size.h
    local notch = island.notch
    local h = math.max(island.menuBar or 0, if notch then notch.h else 0, 24)
    local layer = { key = "components", w = width, h = height, align = "topLeading" }
    local left, right = components.split(list, notch ~= nil)
    if notch then
        layer[#layer + 1] = ui.stack{ key = "left", w = notch.x, h = h, align = "topLeading",
            stripItems(left, h, "left") }
        if #right > 0 then
            layer[#layer + 1] = ui.stack{ key = "right", w = math.max(0, width - notch.x - notch.w), h = h,
                dx = notch.x + notch.w, align = "topLeading", stripItems(right, h, "right") }
        end
    else
        layer[#layer + 1] = ui.stack{ key = "middle", w = width, h = h, align = "topLeading", stripItems(left, h, nil) }
    end
    local open = ctx.state.component
    local shown = nil
    for _, m in list do
        if m.id == open then shown = m end
    end
    if shown and shown.expanded then
        layer[#layer + 1] = ui.stack{ key = "panel", w = width, h = height, align = "top",
            frost(ui.component, { key = "panel-" .. shown.id, id = shown.id, view = shown.expanded, w = PANEL_W,
                align = "top", dy = h + 8, pad = 14, radius = 20, material = C.style.overlayMaterial, fill = C.panel,
                border = C.rim, borderWidth = colors.HAIRLINE,
                shadow = C.shadowStrong, shadowRadius = 24, shadowOffset = { x = 0, y = 8 },
                appear = { opacity = 0, dy = -12, scale = 0.95, animate = MOTION },
                exit = { opacity = 0, dy = -8, animate = 0.16 },
                onOutsidePress = closeComponent }, C.style.blur) }
    else
        ctx.state.component = nil
    end
    return ui.stack(layer)
end

-- The sheet tree is rebuilt only when what it shows changes (model, query, size, field), not on
-- every render while it is open: a big config is ~1000 nodes and render has an 8 ms budget.
-- The handlers are module-level, so a cached tree never holds stale ones.
local function sheetView(ctx, w: number, h: number)
    local state = ctx.state
    local base = sheetModel(ctx)
    local model = base
    local query = state.query or ""
    local inputKey = "q" .. (state.inputSeq or 0)
    local focus = mode.focusGroup(currentMode(ctx), state.followMode ~= false)
    local layout = if state.followLayout ~= false then focusedLayout(ctx) else nil
    local runs = state.runs ~= false
    local c = state.viewCache
    if c and c.model == base and c.query == query and c.w == w and c.h == h and c.inputKey == inputKey
        and c.focus == focus and c.layout == layout and c.runs == runs and c.colors == C then
        return c.tree
    end
    if layout then
        local m = table.clone(model)
        m.groups = search.forLayout(model.groups, layout)
        model = m
    end
    -- With a query, Return runs the first runnable match; the sheet marks it (run.first gives
    -- nothing for a query with nothing to search for, such as spaces or "+").
    local returnCommand, returnID = nil, nil
    if runs and query ~= "" then
        returnCommand, returnID = run.first(model.groups, model.workspaces, focus, query)
    end
    state.returnCommand = returnCommand
    local tree = view.render(model, {
        w = w, h = h, query = query, inputKey = inputKey, focus = focus, layout = layout,
        runs = runs, returnID = returnID, returnCommand = returnCommand, colors = C,
        onChange = SHEET_ENV.onChange, onCancel = SHEET_ENV.onCancel,
        onKey = SHEET_ENV.onKey, onOutside = SHEET_ENV.onOutside, onRun = SHEET_ENV.onRun,
    })
    state.viewCache = { model = base, query = query, w = w, h = h, inputKey = inputKey, focus = focus,
        layout = layout, runs = runs, colors = C, tree = tree }
    return tree
end

function render(ctx)
    C = colors.pick(ctx.data.vars, savedStyle(ctx))
    MOTION = C.style.motion
    local island = ctx.data.island
    if not island then
        return ui.box{ w = 0, h = 0 }
    end
    local width, height = island.size.w, island.size.h
    local state = ctx.state
    local layers = { w = width, h = height, align = "center" }
    local strip = componentLayer(ctx, island)
    if strip then layers[#layers + 1] = strip end
    if state.sheet then
        local top = (island.menuBar or 0)
        layers[#layers + 1] = ui.stack{ key = "sheetLayer", w = width, h = height - top, dy = top / 2, align = "center",
            sheetView(ctx, width, height - top) }
    end
    local map = columnMapLayer(ctx, island)
    if map then layers[#layers + 1] = map end
    local chip = meetingLayer(ctx, island)
    if chip then layers[#layers + 1] = chip end
    -- Notices keep drawing above the sheet, and under the meeting chip when it shows.
    local notice = noticeLayer(ctx, island, chip ~= nil)
    if notice then layers[#layers + 1] = notice end
    return ui.stack(layers)
end
